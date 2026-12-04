import 'api_client.dart';

/// Translation and provider credentials stay on the application backend.
Future<Json> readInsideStory(
  String quarter,
  String lesson,
  String language, {
  required ApiClient api,
}) async {
  if (!RegExp(r'^\d{4}-0[1-4]$').hasMatch(quarter) ||
      !RegExp(r'^\d{2}$').hasMatch(lesson) ||
      !['rw', 'en', 'fr', 'sw'].contains(language)) {
    throw const ApiFailure('CONTENT_UNPUBLISHED');
  }
  final data = await api.get('/api/study/v1', {
    'resource': 'inside-story',
    'quarter': quarter,
    'lesson': lesson,
    'language': language,
  });
  if (field(data, 'contentHtml').trim().isEmpty ||
      field(data, 'language') != language ||
      (language == 'rw' && data['aiAssisted'] != true)) {
    throw const ApiFailure('AI_UNAVAILABLE');
  }
  return data;
}
