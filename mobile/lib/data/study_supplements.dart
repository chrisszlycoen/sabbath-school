import 'api_client.dart';

/// Additional readings come from the same publisher and selected language.
Future<Json> readInsideStory(
  String quarter,
  String lesson,
  String language, {
  ApiClient? api,
}) async {
  if (!RegExp(r'^\d{4}-0[1-4]$').hasMatch(quarter) ||
      !RegExp(r'^\d{2}$').hasMatch(lesson) ||
      !['rw', 'en', 'fr', 'sw'].contains(language)) {
    throw const ApiFailure('CONTENT_UNPUBLISHED');
  }
  final client = api ?? ApiClient('https://sabbath-school.adventech.io');
  final locale = language == 'rw' ? 'kin' : language;
  final root = '/api/v2/$locale/quarterlies/$quarter/lessons/$lesson';
  try {
    final index = await client.get('$root/index.json');
    final story = records(index['days'])
        .where(
          (day) =>
              RegExp(r'^(?:\d{2}-)?inside-story$').hasMatch(field(day, 'id')),
        )
        .firstOrNull;
    if (story == null) throw const ApiFailure('CONTENT_UNPUBLISHED');
    final id = field(story, 'id');
    final reading = await client.get('$root/days/$id/read/index.json');
    final content = field(reading, 'content');
    if (content.trim().isEmpty) throw const ApiFailure('CONTENT_UNPUBLISHED');
    return {'title': field(reading, 'title'), 'contentHtml': content};
  } on ApiFailure catch (error) {
    if (error.code == 'CONTENT_UNAVAILABLE') {
      throw const ApiFailure('CONTENT_UNPUBLISHED');
    }
    rethrow;
  } finally {
    if (api == null) client.close();
  }
}
