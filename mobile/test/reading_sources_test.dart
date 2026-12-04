import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/notebook.dart';
import 'package:rca_sda_mobile/ui/reading_selection.dart';

void main() {
  const source = {
    'id': 'chapter:kjv:John:3',
    'kind': 'chapter',
    'title': 'John 3',
    'translation': 'kjv',
    'language': 'en',
    'book': 'John',
    'bookName': 'John',
    'chapter': 3,
    'verseTexts': [
      {'number': 16, 'text': 'For God so loved the world'},
      {'number': 17, 'text': 'For God sent not his Son to condemn the world'},
      {'number': 18, 'text': 'He that believeth on him'},
    ],
  };
  test(
    'selection starting inside a verse retains the actual first and last verse',
    () {
      final result = selectedReadingSource(
        source,
        'loved the world\n17  For God sent not his Son',
      );
      expect(result['kind'], 'verse');
      expect(result['firstVerse'], 16);
      expect(result['lastVerse'], 17);
      expect(result['translation'], 'kjv');
      expect(result.containsKey('verseTexts'), isFalse);
      expect(
        selectedReadingSource(source, 'believeth on him')['firstVerse'],
        18,
      );
      expect(
        selectedReadingSource(source, 'the world')['kind'],
        'chapter',
        reason: 'Repeated fragments must not invent a verse location.',
      );
    },
  );

  testWidgets(
    'notebook editor retains the complete quotation and source after editing and reopening',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final state = (await tester.runAsync(AppState.load))!;
      final passage = {
        ...selectedReadingSource(
          source,
          '16 For God so loved the world 17 For God sent not his Son to condemn the world',
        ),
        'label': 'John 3:16–17',
        'text':
            '16 For God so loved the world\n17 For God sent not his Son to condemn the world',
      };
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: const Scaffold(body: Text('Home')),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => NotebookEditor(state: state, passages: [passage]),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Keep both verses together.',
      );
      await tester.tap(find.text('Save note'));
      await tester.pumpAndSettle();
      var block = (state.notebooks.single['blocks'] as List).single as Map;
      expect(block['quote'], passage['text']);
      expect(block['source'], passage);
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              NotebookEditor(state: state, entry: state.notebooks.single),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Open source passage'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'A saved passage');
      await tester.tap(find.text('Save note'));
      await tester.pumpAndSettle();
      block = (state.notebooks.single['blocks'] as List).single as Map;
      expect(block['source'], passage);
      expect(block['quote'], passage['text']);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );
}
