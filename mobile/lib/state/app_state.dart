import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/api_client.dart';

const languageNames = {
  'rw': 'Ikinyarwanda',
  'en': 'English',
  'fr': 'Français',
  'sw': 'Kiswahili',
};

class AppState extends ChangeNotifier {
  AppState._(this.storage, this.messages);
  final SharedPreferences storage;
  final Map<String, Map<String, String>> messages;
  String language = 'rw';
  String appearance = 'light';
  double readerSize = 20;
  bool serif = true;
  String server = '';
  late ApiClient api;
  final List<Json> saved = [];
  final List<Json> history = [];
  final Set<String> completed = {};

  static Future<AppState> load({SharedPreferences? preferences}) async {
    final messages = <String, Map<String, String>>{};
    for (final code in languageNames.keys) {
      messages[code] = Map<String, String>.from(
        jsonDecode(await rootBundle.loadString('assets/i18n/$code.json')),
      );
    }
    final prefs = preferences ?? await SharedPreferences.getInstance();
    final state = AppState._(prefs, messages);
    final lang = prefs.getString('language');
    state.language = languageNames.containsKey(lang) ? lang! : 'rw';
    final theme = prefs.getString('appearance');
    state.appearance = ['light', 'sepia', 'dark'].contains(theme)
        ? theme!
        : 'light';
    final size = prefs.getDouble('readerSize') ?? 20;
    state.readerSize = size.isFinite ? size.clamp(16, 32).toDouble() : 20;
    state.serif = prefs.getBool('serif') ?? true;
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
    for (final entry in [('saved', state.saved), ('history', state.history)]) {
      try {
        entry.$2.addAll(records(jsonDecode(prefs.getString(entry.$1) ?? '[]')));
      } on FormatException {
        /* A damaged local value must not prevent reading. */
      }
    }
    state.completed.addAll(prefs.getStringList('completed') ?? []);
    return state;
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
    language = value;
    notifyListeners();
    await storage.setString('language', value);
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

  Future<void> setSerif(bool value) async {
    serif = value;
    notifyListeners();
    await storage.setBool('serif', value);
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

  Future<void> record(Json item) async {
    history.removeWhere((row) => row['id'] == item['id']);
    history.insert(0, item);
    if (history.length > 40) history.removeRange(40, history.length);
    await storage.setString('history', jsonEncode(history));
    notifyListeners();
  }

  Future<void> toggleDay(String id) async {
    completed.contains(id) ? completed.remove(id) : completed.add(id);
    notifyListeners();
    await storage.setStringList('completed', completed.toList());
  }
}
