import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../state/app_state.dart';
import 'api_client.dart';

const sabbathChannel = MethodChannel('rw.rcasda.app/sabbath');

/// API timestamps carry the selected city's offset. Keep that wall clock for
/// display; DateTime.parse would otherwise convert it to the phone's time zone.
DateTime? sunsetCityClock(String value) {
  final wall = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}',
  ).stringMatch(value);
  return wall == null ? null : DateTime.tryParse(wall);
}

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
      await sabbathChannel.invokeMethod<bool>('enable', {'enabled': false});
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
  final town = state.sabbathCity?.id;
  if (town == null) {
    throw const FormatException('Choose a Sabbath location first');
  }
  final weeks = await Future.wait(
    List.generate(
      8,
      (week) => state.api.get('/api/sunset', {'town': town, 'week': '$week'}),
    ),
  );
  // Older servers ignore the week parameter. Schedule their one available
  // window once, and refresh it more often when the app is opened.
  final unique = <int, Map<String, int>>{};
  for (final week in weeks) {
    final start = DateTime.parse(field(week, 'begins')).millisecondsSinceEpoch;
    final end = DateTime.parse(field(week, 'ends')).millisecondsSinceEpoch;
    if (end <= start) throw const FormatException('Invalid Sabbath window');
    unique[start] = {'start': start, 'end': end};
  }
  await sabbathChannel.invokeMethod<void>('schedule', {
    'title': state.t('Happy Sabbath'),
    'body': state.t('Take a moment to read, reflect and pray.'),
    'times': unique.values.toList(),
  });
  await state.storage.setInt('sabbathReminderWindows', unique.length);
}
