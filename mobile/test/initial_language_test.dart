import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'first launch respects the phone language priority and English fallback',
    () {
      expect(
        AppState.initialLanguage([
          const Locale('fr', 'CA'),
          const Locale('en'),
        ]),
        'fr',
      );
      expect(
        AppState.initialLanguage([
          const Locale('de'),
          const Locale('sw', 'KE'),
        ]),
        'sw',
      );
      expect(AppState.initialLanguage([const Locale('rw')]), 'rw');
      expect(AppState.initialLanguage([const Locale('de')]), 'en');
      expect(AppState.initialLanguage([]), 'en');
    },
  );
  test('a saved language choice survives a phone language change', () async {
    SharedPreferences.setMockInitialValues({'language': 'fr'});
    final state = await AppState.load(preferredLocales: [const Locale('en')]);
    expect(state.language, 'fr');
    state.api.close();
    state.dispose();
  });
  test(
    'invalid saved settings fall back to the supported phone language',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'invalid'});
      final state = await AppState.load(preferredLocales: [const Locale('sw')]);
      expect(state.language, 'sw');
      state.api.close();
      state.dispose();
    },
  );
}
