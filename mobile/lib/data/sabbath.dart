import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../state/app_state.dart';
import 'api_client.dart';

const sabbathChannel = MethodChannel('rw.rcasda.app/sabbath');
bool isSabbath(Json times, DateTime now) {
  final start = DateTime.tryParse(field(times, 'begins'));
  final end = DateTime.tryParse(field(times, 'ends'));
  return start != null &&
      end != null &&
      !now.isBefore(start) &&
      now.isBefore(end);
}

Future<bool> enableSabbathReminders(AppState state, bool enabled) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  final allowed =
      await sabbathChannel.invokeMethod<bool>('enable', {'enabled': enabled}) ??
      false;
  await state.storage.setBool('sabbathReminders', enabled && allowed);
  if (enabled && allowed) {
    try {
      await scheduleSabbathReminders(state);
    } catch (_) {
      await state.storage.setBool('sabbathReminders', false);
      rethrow;
    }
  }
  return allowed;
}

Future<void> scheduleSabbathReminders(AppState state) async {
  if (kIsWeb ||
      defaultTargetPlatform != TargetPlatform.android ||
      state.storage.getBool('sabbathReminders') != true) {
    return;
  }
  final town = state.storage.getString('town') ?? 'kigali';
  final weeks = await Future.wait(
    List.generate(
      8,
      (week) => state.api.get('/api/sunset', {'town': town, 'week': '$week'}),
    ),
  );
  await sabbathChannel.invokeMethod<void>('schedule', {
    'title': state.t('Happy Sabbath'),
    'body': state.t('Take a moment to read, reflect and pray.'),
    'times': [
      for (final week in weeks)
        {
          'start': DateTime.parse(field(week, 'begins')).millisecondsSinceEpoch,
          'end': DateTime.parse(field(week, 'ends')).millisecondsSinceEpoch,
        },
    ],
  });
}
