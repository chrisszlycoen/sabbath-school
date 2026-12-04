// SDK codecs are needed to exercise the actual plugin platform-channel contract.
// ignore_for_file: implementation_imports
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_mobile_ads/src/ad_instance_manager.dart';
import 'package:google_mobile_ads/src/ump/user_messaging_codec.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rca_sda_mobile/data/api_client.dart';
import 'package:rca_sda_mobile/data/ad_policy.dart';
import 'package:rca_sda_mobile/state/ads_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const eligible = AdEligibility(
    contentLanguages: {'en'},
    rightsApproved: true,
    placementApproved: true,
    policyReviewed: true,
    audienceReviewed: true,
    hasContent: true,
  );
  final sdk = MethodChannel(
    'plugins.flutter.io/google_mobile_ads',
    StandardMethodCodec(AdMessageCodec()),
  );
  final ump = MethodChannel(
    'plugins.flutter.io/google_mobile_ads/ump',
    StandardMethodCodec(UserMessagingCodec()),
  );
  final calls = <MethodCall>[];
  var consent = true;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    calls.clear();
    consent = true;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ump, (call) async {
      calls.add(call);
      return call.method == 'ConsentInformation#canRequestAds' ? consent : null;
    });
    messenger.setMockMethodCallHandler(sdk, (call) async {
      calls.add(call);
      return call.method == 'MobileAds#initialize'
          ? InitializationStatus({})
          : null;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(sdk, null);
    messenger.setMockMethodCallHandler(ump, null);
  });
  ApiClient api({bool enabled = true}) => ApiClient(
    'https://example.org',
    client: MockClient(
      (request) async => http.Response(
        jsonEncode({
          'disabled': !enabled,
          'testEnabled': enabled,
          'productionEnabled': false,
        }),
        200,
      ),
    ),
  );

  test('production build configuration cannot request advertising', () async {
    expect(AdsController.productionEnabled, false);
    if (AdsController.testBuild) return;
    final client = api();
    final controller = AdsController(client);
    await controller.setScreen(eligible);
    expect(calls, isEmpty);
    expect(controller.banner, isNull);
    controller.dispose();
    client.close();
  });

  test(
    'test banner loads only after consent and uses the official NPA test request',
    () async {
      final client = api();
      final controller = AdsController(client);
      try {
        await controller.setScreen(eligible);
        final methods = calls.map((c) => c.method).toList();
        expect(
          methods.indexOf('ConsentInformation#canRequestAds'),
          lessThan(methods.indexOf('MobileAds#initialize')),
        );
        final load = calls.singleWhere((c) => c.method == 'loadBannerAd');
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
        await controller.setScreen(
          const AdEligibility(contentLanguages: {'rw'}),
        );
        expect(controller.visible, false);
        expect(controller.banner, isNull);
        expect(calls.any((c) => c.method == 'disposeAd'), true);
      } finally {
        controller.dispose();
        client.close();
      }
    },
    skip: !AdsController.testBuild
        ? 'Run with --dart-define=ENABLE_ADMOB_TESTS=true'
        : false,
  );

  test(
    'remote kill and declined consent prevent SDK initialization',
    () async {
      for (final enabled in [false, true]) {
        calls.clear();
        consent = false;
        final client = api(enabled: enabled);
        final controller = AdsController(client);
        try {
          await controller.setScreen(eligible);
          expect(
            calls.any(
              (c) =>
                  c.method == 'MobileAds#initialize' ||
                  c.method == 'loadBannerAd',
            ),
            false,
          );
          expect(controller.visible, false);
        } finally {
          controller.dispose();
          client.close();
        }
      }
    },
    skip: !AdsController.testBuild
        ? 'Run with --dart-define=ENABLE_ADMOB_TESTS=true'
        : false,
  );

  test(
    'late remote responses cannot request ads after changing to a blocked language',
    () async {
      final response = Completer<http.Response>();
      final requested = Completer<void>();
      final client = ApiClient(
        'https://example.org',
        client: MockClient((request) {
          requested.complete();
          return response.future;
        }),
      );
      final controller = AdsController(client);
      try {
        final pending = controller.setScreen(eligible);
        await requested.future;
        await controller.setScreen(
          const AdEligibility(contentLanguages: {'sw'}),
        );
        response.complete(
          http.Response(
            '{"disabled":false,"testEnabled":true,"productionEnabled":false}',
            200,
          ),
        );
        await pending;
        expect(calls, isEmpty);
        expect(controller.banner, isNull);
        expect(controller.visible, false);
      } finally {
        controller.dispose();
        client.close();
      }
    },
    skip: !AdsController.testBuild
        ? 'Run with --dart-define=ENABLE_ADMOB_TESTS=true'
        : false,
  );
}
