// Exercise the installed SDK's channel contract without external requests.
// ignore_for_file: implementation_imports
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' hide AppState;
import 'package:google_mobile_ads/src/ad_instance_manager.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/data/ad_policy.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/app.dart';
import 'package:rca_sda_mobile/main_full_ad_test.dart';
import 'package:rca_sda_mobile/state/ads_controller.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/policy_banner.dart';
import 'package:rca_sda_mobile/ui/publications.dart';
import 'package:rca_sda_mobile/ui/privacy.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  Completer<void>? configuration;
  final channel = MethodChannel(
    'plugins.flutter.io/google_mobile_ads',
    StandardMethodCodec(AdMessageCodec()),
  );
  const samplePage = AdEligibility(
    contentLanguages: {'en'},
    rightsApproved: true,
    placementApproved: true,
    hasContent: true,
    placementKey: 'book:3',
  );
  setUp(() {
    calls.clear();
    configuration = null;
    AdsController.acceptDeviceSamples(false);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'MobileAds#updateRequestConfiguration') {
            await configuration?.future;
          }
          return call.method == 'MobileAds#initialize'
              ? InitializationStatus({})
              : null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          SystemChannels.platform_views,
          (_) async => null,
        );
  });
  tearDown(() {
    AdsController.acceptDeviceSamples(false);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
  });
  ApiClient noRemote() => ApiClient(
    'https://example.org',
    client: MockClient((request) async {
      fail(
        'Device samples must not change or depend on the live advertising switch.',
      );
    }),
  );

  for (final accepted in [false, true]) {
    testWidgets(
      'full app keeps saved data after choosing sample ads: $accepted',
      (tester) async {
        SharedPreferences.setMockInitialValues({'language': 'en'});
        final state = (await tester.runAsync(AppState.load))!;
        state.api.close();
        state.api = ApiClient(
          'https://example.org',
          client: MockClient(
            (request) async => http.Response(
              jsonEncode({
                'begins': DateTime.now()
                    .add(const Duration(days: 3))
                    .toIso8601String(),
                'ends': DateTime.now()
                    .add(const Duration(days: 4))
                    .toIso8601String(),
                'translations': [],
                'collections': [],
                'plans': [],
              }),
              200,
            ),
          ),
        );
        await state.toggleSaved({
          'id': 'retained-bookmark',
          'title': 'Saved before testing',
        });
        await tester.pumpWidget(FullAppAdTest(state: state));
        await tester.pumpAndSettle();
        expect(calls, isEmpty);
        await tester.tap(
          find.text(
            accepted ? 'Enable sample banners' : 'Continue without ads',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(RcaApp), findsOneWidget);
        expect(tester.widget<RcaApp>(find.byType(RcaApp)).state, same(state));
        expect(state.saved.single['id'], 'retained-bookmark');
        expect(state.storage.getBool('sampleAdsTestConsent:v1'), accepted);
        expect(AdsController.deviceSamplesAccepted, accepted);
        expect(
          calls,
          isEmpty,
          reason: 'The home screen is not an advertising placement.',
        );
        await tester.pumpWidget(MaterialApp(home: PrivacyPage(state: state)));
        await tester.scrollUntilVisible(
          find.textContaining('sample-ad test build'),
          300,
        );
        expect(find.text('Advertising is currently disabled.'), findsNothing);
        expect(
          find.textContaining('Sample ads earn no revenue.'),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        state.api.close();
        state.dispose();
      },
      skip: !AdsController.deviceTestBuild,
    );
  }

  testWidgets('device samples require their own build and explicit opt-in', (
    tester,
  ) async {
    final api = noRemote();
    final controller = AdsController(api, deviceSample: true);
    await controller.setScreen(samplePage);
    expect(calls, isEmpty);
    AdsController.acceptDeviceSamples(true);
    if (AdsController.deviceTestBuild) {
      await controller.setScreen(samplePage);
      final load = calls.singleWhere((call) => call.method == 'loadBannerAd');
      expect(
        load.arguments['adUnitId'],
        'ca-app-pub-3940256099942544/6300978111',
      );
      final request = load.arguments['request'] as AdRequest;
      expect(request.nonPersonalizedAds, true);
      expect(request.keywords, isNull);
      expect(request.contentUrl, isNull);
      final ad = controller.banner!;
      ad.listener.onAdLoaded!(ad);
      expect(controller.visible, true);
      expect(
        samplePage.allowed,
        false,
        reason: 'Sample testing grants no monetization approval.',
      );
      AdsController.acceptDeviceSamples(false);
      expect(controller.visible, false);
      expect(controller.banner, isNull);
    } else {
      await controller.setScreen(samplePage);
      expect(calls, isEmpty);
    }
    controller.dispose();
    api.close();
  });

  testWidgets(
    'unsupported, mixed, private, empty and unauthorized pages never request samples',
    (tester) async {
      AdsController.acceptDeviceSamples(true);
      final api = noRemote();
      final controller = AdsController(api, deviceSample: true);
      for (final page in [
        for (final languages in [
          {'rw'},
          {'sw'},
          {'en', 'rw'},
          <String>{},
        ])
          AdEligibility(
            contentLanguages: languages,
            rightsApproved: true,
            placementApproved: true,
            hasContent: true,
          ),
        const AdEligibility(
          contentLanguages: {'en'},
          rightsApproved: true,
          placementApproved: true,
          hasContent: true,
          personal: true,
        ),
        const AdEligibility(
          contentLanguages: {'en'},
          rightsApproved: true,
          placementApproved: true,
        ),
        const AdEligibility(
          contentLanguages: {'en'},
          placementApproved: true,
          hasContent: true,
        ),
        const AdEligibility(
          contentLanguages: {'en'},
          rightsApproved: true,
          hasContent: true,
        ),
      ]) {
        await controller.setScreen(page);
        expect(controller.banner, isNull);
      }
      expect(calls, isEmpty);
      controller.dispose();
      api.close();
    },
  );

  testWidgets(
    'leaving during SDK configuration prevents initialization and loading',
    (tester) async {
      AdsController.acceptDeviceSamples(true);
      configuration = Completer<void>();
      final api = noRemote();
      final controller = AdsController(api, deviceSample: true);
      final pending = controller.setScreen(samplePage);
      await tester.pump();
      controller.deactivate();
      configuration!.complete();
      await pending;
      expect(
        calls.any(
          (call) =>
              call.method == 'MobileAds#initialize' ||
              call.method == 'loadBannerAd',
        ),
        false,
      );
      controller.dispose();
      api.close();
    },
    skip: !AdsController.deviceTestBuild,
  );

  testWidgets('a timed out sample cannot later appear', (tester) async {
    AdsController.acceptDeviceSamples(true);
    final api = noRemote();
    final controller = AdsController(api, deviceSample: true);
    await controller.setScreen(samplePage);
    final ad = controller.banner!;
    await tester.pump(const Duration(seconds: 31));
    ad.listener.onAdLoaded!(ad);
    expect(controller.visible, false);
    expect(controller.sampleStatus, contains('unavailable'));
    controller.dispose();
    api.close();
  }, skip: !AdsController.deviceTestBuild);

  testWidgets(
    'book reader automatically loads a spaced footer and removes it on language change',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final state = (await tester.runAsync(AppState.load))!;
      state.api.close();
      state.api = ApiClient(
        'https://example.org',
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'book': {
                'id': 'test-book',
                'title': 'Test book',
                'languageCode': 'en',
                'pageCount': 20,
                'rights': {'status': 'authorized', 'appRedistribution': true},
              },
              'page': {
                'number': 3,
                'paragraphs': ['The source paragraph remains readable.'],
              },
            }),
            200,
          ),
        ),
      );
      AdsController.acceptDeviceSamples(true);
      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [adsRouteObserver],
          home: PublicationReader(
            state: state,
            bookId: 'test-book',
            initialPage: 3,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('source paragraph'), findsOneWidget);
      final load = calls.singleWhere((call) => call.method == 'loadBannerAd');
      final ad = instanceManager.adFor(load.arguments['adId'])! as BannerAd;
      // Deliver the SDK channel event so its own loaded-state tracking is updated.
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(
          MethodCall('onAdEvent', {
            'adId': load.arguments['adId'],
            'eventName': 'onAdLoaded',
          }),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(find.byType(AdWidget), findsOneWidget);
      final adRect = tester.getRect(find.byType(AdWidget));
      final next = tester.getRect(find.byTooltip('Next page'));
      expect(adRect.width, 320);
      expect(next.top - adRect.bottom, greaterThanOrEqualTo(20));
      await state.setLanguage('rw');
      await tester.pumpAndSettle();
      expect(find.byType(AdWidget), findsNothing);
      expect(calls.any((call) => call.method == 'disposeAd'), true);
      expect(ad.adUnitId, 'ca-app-pub-3940256099942544/6300978111');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
    skip: !AdsController.deviceTestBuild,
  );
}
