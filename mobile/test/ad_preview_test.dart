// Exercise the plugin's actual channel codec without making network requests.
// ignore_for_file: implementation_imports
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_mobile_ads/src/ad_instance_manager.dart';
import 'package:rca_sda_mobile/main_ad_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final channel = MethodChannel(
    'plugins.flutter.io/google_mobile_ads',
    StandardMethodCodec(AdMessageCodec()),
  );
  final calls = <MethodCall>[];
  Completer<InitializationStatus>? initialization;
  setUp(() {
    calls.clear();
    initialization = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'MobileAds#initialize') {
            return initialization?.future ?? InitializationStatus({});
          }
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('starting the preview makes no advertising request', (
    tester,
  ) async {
    await tester.pumpWidget(const AdTestApp());
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(find.byType(AdWidget), findsNothing);
    final button = tester.widget<FilledButton>(
      find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    expect(button.onPressed != null, adPreviewEnabled);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'manual test uses only a sample ID and reports recoverable failure',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const AdTestApp());
      await tester.scrollUntilVisible(find.text('Load sample ad'), 200);
      await tester.tap(find.text('Load sample ad'));
      await tester.pump();
      final load = calls.singleWhere((call) => call.method == 'loadBannerAd');
      expect(
        load.arguments['adUnitId'],
        'ca-app-pub-3940256099942544/6300978111',
      );
      final request = load.arguments['request'] as AdRequest;
      expect(request.nonPersonalizedAds, true);
      expect(request.keywords, isNull);
      expect(request.contentUrl, isNull);
      final ad = instanceManager.adFor(load.arguments['adId'])! as BannerAd;
      ad.listener.onAdFailedToLoad!(
        ad,
        LoadAdError(2, 'test', 'network unavailable', null),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('code 2'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byWidgetPredicate((widget) => widget is FilledButton),
            )
            .onPressed,
        isNotNull,
      );
      expect(find.byType(AdWidget), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: !adPreviewEnabled,
  );

  testWidgets('late load after timeout cannot display a banner', (
    tester,
  ) async {
    await tester.pumpWidget(const AdTestApp());
    await tester.tap(find.text('Load sample ad'));
    await tester.pump();
    final load = calls.singleWhere((call) => call.method == 'loadBannerAd');
    final ad = instanceManager.adFor(load.arguments['adId'])! as BannerAd;
    await tester.pump(const Duration(seconds: 31));
    ad.listener.onAdLoaded!(ad);
    await tester.pumpAndSettle();
    expect(find.textContaining('timed out'), findsOneWidget);
    expect(find.byType(AdWidget), findsNothing);
    expect(calls.any((call) => call.method == 'disposeAd'), true);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: !adPreviewEnabled);

  testWidgets('backgrounding cancels a pending initialization', (tester) async {
    initialization = Completer<InitializationStatus>();
    await tester.pumpWidget(const AdTestApp());
    await tester.tap(find.text('Load sample ad'));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    initialization!.complete(InitializationStatus({}));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(calls.any((call) => call.method == 'loadBannerAd'), false);
    expect(find.byType(AdWidget), findsNothing);
    expect(find.textContaining('Paused.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: !adPreviewEnabled);
}
