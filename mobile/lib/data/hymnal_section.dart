const englishHymnal = 'sda-hymnal-en';
const lastEnglishHymn = 695;
const firstResponsiveReading = 696;
const lastResponsiveReading = 920;

enum HymnalSection { hymns, readings }

bool isResponsiveReading(String collection, int number) =>
    collection == englishHymnal &&
    number >= firstResponsiveReading &&
    number <= lastResponsiveReading;

int hymnReaderStart(String collection, int number) =>
    isResponsiveReading(collection, number) ? firstResponsiveReading : 1;

int hymnReaderEnd(String collection, int number, int total) =>
    collection != englishHymnal
    ? total
    : total.clamp(
        0,
        isResponsiveReading(collection, number)
            ? lastResponsiveReading
            : lastEnglishHymn,
      );
