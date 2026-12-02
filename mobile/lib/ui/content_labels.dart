import '../data/api_client.dart';

String editionDisplayName(Json edition) => switch (field(edition, 'id')) {
  'supplied-fr' => 'Bible française',
  'supplied-sw' => 'Biblia ya Kiswahili',
  'supplied-en' => 'Holy Bible',
  _ =>
    field(edition, 'name')
        .replaceFirst(
          RegExp(
            r'\s*[·—–]\s*(fichier fourni|supplied file|fayili iliyotolewa).*$',
            caseSensitive: false,
          ),
          '',
        )
        .trim(),
};
