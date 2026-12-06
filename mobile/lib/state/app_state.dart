import 'dart:convert';
import 'dart:ui' show Locale, PlatformDispatcher;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/api_client.dart';
import '../data/city_catalogue.dart';
import '../data/app_fonts.dart';
import 'ads_controller.dart';

const languageNames = {
  'rw': 'Ikinyarwanda',
  'en': 'English',
  'fr': 'Français',
  'sw': 'Kiswahili',
};

class AppState extends ChangeNotifier {
  AppState._(this.storage, this.messages, this._now);
  final SharedPreferences storage;
  final Map<String, Map<String, String>> messages;
  final DateTime Function() _now;
  static const historyLifetime = Duration(days: 2);
  static const historyLimit = 40;
  String language = 'en';
  String get hymnLanguage => ['en', 'fr'].contains(language) ? 'en' : 'rw';
  bool publicationGrid = true;
  String appearance = 'light';
  double readerSize = 20;
  double lineSpacing = 1.85;
  bool serif = true;
  String appFont = 'system';
  String? get fontFamily => appFontOption(appFont).family;
  static const playbackSpeeds = [.5, .75, .9, 1.0, 1.1, 1.25, 1.5, 2.0];
  double playbackSpeed = 1;
  final Map<int, int> hymnRecordings = {};
  String server = '';
  late ApiClient api;
  late CityCatalogue cities;
  SabbathCity? get sabbathCity => cities.byId[storage.getString('town')];
  final List<Json> saved = [];
  final List<Json> history = [];
  final List<Json> notebooks = [];
  final Set<String> completed = {};

  static Future<AppState> load({
    SharedPreferences? preferences,
    DateTime Function()? now,
    List<Locale>? preferredLocales,
  }) async {
    registerFontLicenses();
    final messages = <String, Map<String, String>>{};
    for (final code in languageNames.keys) {
      messages[code] = Map<String, String>.from(
        jsonDecode(await rootBundle.loadString('assets/i18n/$code.json')),
      );
    }
    final prefs = preferences ?? await SharedPreferences.getInstance();
    final state = AppState._(prefs, messages, now ?? DateTime.now);
    state.cities = await CityCatalogue.load();
    final audioLinks =
        jsonDecode(
              await rootBundle.loadString(
                'assets/data/hymn_audio_matches.json',
              ),
            )
            as Map<String, dynamic>;
    for (final row in records(audioLinks['matches'])) {
      state.hymnRecordings[number(row, 'kinyarwanda')] = number(row, 'english');
    }
    final speed = prefs.getDouble('playbackSpeed') ?? 1;
    state.playbackSpeed = playbackSpeeds.contains(speed) ? speed : 1;
    final lang = prefs.getString('language');
    state.language = languageNames.containsKey(lang)
        ? lang!
        : initialLanguage(
            preferredLocales ?? PlatformDispatcher.instance.locales,
          );
    final theme = prefs.getString('appearance');
    state.appearance = ['light', 'sepia', 'dark'].contains(theme)
        ? theme!
        : 'light';
    final size = prefs.getDouble('readerSize') ?? 20;
    state.readerSize = size.isFinite ? size.clamp(16, 32).toDouble() : 20;
    final spacing = prefs.getDouble('lineSpacing') ?? 1.85;
    state.lineSpacing = spacing.isFinite ? spacing.clamp(1.3, 2.4) : 1.85;
    state.serif = prefs.getBool('serif') ?? true;
    state.publicationGrid = prefs.getBool('publicationGrid') ?? true;
    state.appFont = appFontOption(prefs.getString('appFont') ?? 'system').id;
    const compiledServer = String.fromEnvironment('API_BASE_URL');
    const allowOverride = bool.fromEnvironment('ALLOW_BACKEND_OVERRIDE');
    final storedServer = prefs.getString('server') ?? '';
    state.server = allowOverride && ApiClient.validServer(storedServer)
        ? storedServer
        : compiledServer;
    if (state.server.isNotEmpty && !ApiClient.validServer(state.server)) {
      throw StateError('API_BASE_URL must be an HTTPS origin.');
    }
    state.api = ApiClient(state.server);
    for (final entry in [
      ('saved', state.saved),
      ('history', state.history),
      ('notebooks:v1', state.notebooks),
    ]) {
      try {
        entry.$2.addAll(records(jsonDecode(prefs.getString(entry.$1) ?? '[]')));
      } on FormatException {
        /* A damaged local value must not prevent reading. */
      } on TypeError {
        /* Ignore invalid legacy storage rather than blocking the app. */
      }
    }
    await state.pruneHistory(notify: false);
    state.completed.addAll(prefs.getStringList('completed') ?? []);
    return state;
  }

  static String initialLanguage(List<Locale> preferred) {
    for (final locale in preferred) {
      if (languageNames.containsKey(locale.languageCode)) {
        return locale.languageCode;
      }
    }
    return 'en';
  }

  String t(String key, [Map<String, Object> values = const {}]) {
    var text = messages[language]?[key] ?? key;
    values.forEach(
      (name, value) => text = text.replaceAll('{$name}', '$value'),
    );
    return text;
  }

  Future<void> setLanguage(String value) async {
    if (!languageNames.containsKey(value)) return;
    AdsController.deactivateAll();
    language = value;
    notifyListeners();
    await storage.setString('language', value);
  }

  Future<void> setSabbathCity(SabbathCity city) async {
    await storage.setString('town', city.id);
    notifyListeners();
  }

  Future<void> setPublicationGrid(bool value) async {
    publicationGrid = value;
    notifyListeners();
    await storage.setBool('publicationGrid', value);
  }

  Future<void> setAppearance(String value) async {
    appearance = value;
    notifyListeners();
    await storage.setString('appearance', value);
  }

  Future<void> setSize(double value) async {
    readerSize = value.clamp(16, 32).toDouble();
    notifyListeners();
    await storage.setDouble('readerSize', readerSize);
  }

  Future<void> setLineSpacing(double value) async {
    lineSpacing = value.clamp(1.3, 2.4);
    notifyListeners();
    await storage.setDouble('lineSpacing', lineSpacing);
  }

  Future<void> setAppFont(String value) async {
    if (!appFonts.any((font) => font.id == value)) return;
    appFont = value;
    notifyListeners();
    await storage.setString('appFont', value);
  }

  Future<void> setSerif(bool value) async {
    serif = value;
    notifyListeners();
    await storage.setBool('serif', value);
  }

  Future<void> setPlaybackSpeed(double value) async {
    if (!playbackSpeeds.contains(value)) return;
    playbackSpeed = value;
    notifyListeners();
    await storage.setDouble('playbackSpeed', value);
  }

  int? hymnRecording(String collection, int hymn) {
    if (collection == 'sda-hymnal-en' && hymn >= 1 && hymn <= 695) return hymn;
    return collection == 'sda-hymnal-rw' ? hymnRecordings[hymn] : null;
  }

  Future<void> setServer(String value) async {
    if (!ApiClient.validServer(value)) throw const ApiFailure('INVALID_SERVER');
    api.close();
    server = value.replaceAll(RegExp(r'/$'), '');
    api = ApiClient(server);
    notifyListeners();
    await storage.setString('server', server);
  }

  bool isSaved(String id) => saved.any((item) => item['id'] == id);
  Future<void> toggleSaved(Json item) async {
    final index = saved.indexWhere((row) => row['id'] == item['id']);
    if (index >= 0) {
      saved.removeAt(index);
    } else {
      saved.insert(0, {...item, 'note': ''});
    }
    notifyListeners();
    await storage.setString('saved', jsonEncode(saved));
  }

  Future<void> saveNote(String id, String note) async {
    final index = saved.indexWhere((row) => row['id'] == id);
    if (index < 0) return;
    saved[index] = {...saved[index], 'note': note};
    notifyListeners();
    await storage.setString('saved', jsonEncode(saved));
  }

  Future<void> saveNotebook(Json entry) async {
    final next = [entry, ...notebooks.where((n) => n['id'] != entry['id'])];
    if (!await storage.setString('notebooks:v1', jsonEncode(next))) {
      throw StateError('Notebook could not be saved');
    }
    notebooks
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  Future<void> deleteNotebook(String id) async {
    final next = notebooks.where((n) => n['id'] != id).toList();
    if (!await storage.setString('notebooks:v1', jsonEncode(next))) {
      throw StateError('Notebook could not be saved');
    }
    notebooks
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  Future<void> record(Json item) async {
    await pruneHistory(notify: false);
    history.removeWhere((row) => row['id'] == item['id']);
    history.insert(0, {
      ...item,
      'recordedAt': _now().toUtc().toIso8601String(),
    });
    if (history.length > historyLimit) {
      history.removeRange(historyLimit, history.length);
    }
    await storage.setString('history', jsonEncode(history));
    notifyListeners();
  }

  /// Old entries without a reliable date also expire during migration.
  Future<void> pruneHistory({bool notify = true}) async {
    final now = _now().toUtc();
    final before = history.length;
    history.removeWhere((item) {
      final date = DateTime.tryParse(field(item, 'recordedAt'))?.toUtc();
      return date == null ||
          date.isAfter(now) ||
          !date.add(historyLifetime).isAfter(now);
    });
    if (history.length > historyLimit) {
      history.removeRange(historyLimit, history.length);
    }
    if (history.length == before) return;
    if (notify) notifyListeners();
    await storage.setString('history', jsonEncode(history));
  }

  Duration? get timeUntilHistoryExpiry {
    if (history.isEmpty) return null;
    final expiries = history.map((item) {
      final date = DateTime.tryParse(field(item, 'recordedAt'));
      return date?.add(historyLifetime) ?? _now();
    });
    final first = expiries.reduce((a, b) => a.isBefore(b) ? a : b);
    final remaining = first.difference(_now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Future<void> clearHistory() async {
    history.clear();
    notifyListeners();
    await storage.remove('history');
  }

  Future<void> toggleDay(String id) async {
    completed.contains(id) ? completed.remove(id) : completed.add(id);
    notifyListeners();
    await storage.setStringList('completed', completed.toList());
  }
}
