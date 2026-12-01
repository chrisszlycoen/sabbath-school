import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('migration removes expired, undated and invalid history only', () async {
    final now = DateTime.utc(2026, 12, 1, 12);
    final saved = [
      {'id': 'bookmark', 'note': 'Keep this personal note.'},
    ];
    SharedPreferences.setMockInitialValues({
      'history': jsonEncode([
        {
          'id': 'recent',
          'recordedAt': now
              .subtract(const Duration(hours: 47))
              .toIso8601String(),
        },
        {
          'id': 'boundary',
          'recordedAt': now.subtract(const Duration(days: 2)).toIso8601String(),
        },
        {
          'id': 'expired',
          'recordedAt': now.subtract(const Duration(days: 3)).toIso8601String(),
        },
        {'id': 'undated'},
        {'id': 'invalid', 'recordedAt': 'invalid'},
        {
          'id': 'future',
          'recordedAt': now.add(const Duration(days: 1)).toIso8601String(),
        },
      ]),
      'saved': jsonEncode(saved),
      'completed': ['plan:week:1'],
      'publication:book': 45,
      'appearance': 'dark',
    });
    final state = await AppState.load(now: () => now);
    expect(state.history.map((row) => row['id']), ['recent']);
    expect(jsonDecode(state.storage.getString('history')!), hasLength(1));
    expect(state.saved, saved);
    expect(state.completed, {'plan:week:1'});
    expect(state.storage.getInt('publication:book'), 45);
    expect(state.appearance, 'dark');
    state.api.close();
    state.dispose();
  });

  test(
    'history expires at 48 hours, survives restart, and revisits reset age',
    () async {
      var now = DateTime.utc(2026, 12, 1, 12);
      SharedPreferences.setMockInitialValues({});
      var state = await AppState.load(now: () => now);
      await state.record({'id': 'chapter', 'title': 'John 3'});
      now = now.add(const Duration(hours: 47));
      await state.pruneHistory();
      expect(state.history, hasLength(1));
      expect(state.timeUntilHistoryExpiry, const Duration(hours: 1));
      await state.record({'id': 'chapter', 'title': 'John 3'});
      expect(state.history, hasLength(1));
      state.api.close();
      state.dispose();
      state = await AppState.load(now: () => now);
      now = now.add(const Duration(days: 2));
      await state.pruneHistory();
      expect(state.history, isEmpty);
      expect(jsonDecode(state.storage.getString('history')!), isEmpty);
      state.api.close();
      state.dispose();
    },
  );

  test('history remains bounded and clear keeps intentional saves', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await AppState.load();
    await state.toggleSaved({'id': 'saved', 'title': 'My bookmark'});
    await state.saveNote('saved', 'Keep this note');
    for (var i = 0; i < 60; i++) {
      await state.record({'id': 'reading:$i'});
    }
    expect(state.history, hasLength(AppState.historyLimit));
    expect(state.history.first['id'], 'reading:59');
    await state.clearHistory();
    expect(state.history, isEmpty);
    expect(state.storage.containsKey('history'), isFalse);
    expect(state.saved.single['note'], 'Keep this note');
    state.api.close();
    state.dispose();
  });
}
