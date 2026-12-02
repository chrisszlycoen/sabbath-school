import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rca_sda_mobile/state/app_state.dart';
import 'package:rca_sda_mobile/ui/app_theme.dart';
import 'package:rca_sda_mobile/ui/notebook.dart';

Future<AppState> notesState({String language = 'en', int count = 18}) async {
  SharedPreferences.setMockInitialValues({'language': language});
  final state = await AppState.load();
  state.notebooks.addAll([
    for (var i = 1; i <= count; i++)
      {
        'id': 'note-$i',
        'title': 'Note $i',
        'createdAt': '2026-12-02T09:00:00Z',
        'updatedAt': '2026-12-02T09:00:00Z',
        'blocks': [
          {
            'heading': 'Hope and faith',
            'body': i == 17 ? 'A quiet morning' : 'Sermon notes for the week',
            'quote': '',
            'color': i % 4,
            'bold': false,
          },
        ],
      },
  ]);
  return state;
}

void main() {
  testWidgets(
    'notebook has swipe pages and searches the full saved note text',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = (await tester.runAsync(notesState))!;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme('light'),
          home: NotebookPage(state: state),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Note 1').hitTestable(), findsOneWidget);
      expect(find.textContaining('Page 1 of'), findsOneWidget);
      await tester.drag(
        find.byKey(const ValueKey('notebook-pages')),
        const Offset(-450, 0),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Page 2 of'), findsOneWidget);
      expect(find.text('Note 1').hitTestable(), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('notebook-search')),
        'quiet morning',
      );
      await tester.pumpAndSettle();
      expect(find.text('Note 17').hitTestable(), findsOneWidget);
      expect(find.text('1 note'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('Note 1').hitTestable(), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('notebook-search')),
        'not present',
      );
      await tester.pumpAndSettle();
      expect(find.text('No matching notes'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      state.api.close();
      state.dispose();
    },
  );

  testWidgets(
    'named heading colors update the rendered editor and survive saving',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = (await tester.runAsync(() => notesState(count: 1)))!;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme('light'),
          home: NotebookPage(state: state),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('notebook-card:note-1')));
      await tester.pumpAndSettle();
      expect(find.text('Heading color'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('notebook-style-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('heading-color-2')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('heading-color-preview')))
            .style!
            .color,
        notebookColors[2],
      );
      await tester.tap(find.text('Bold notes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      final heading = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const ValueKey('notebook-heading-0')),
          matching: find.byType(EditableText),
        ),
      );
      final body = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const ValueKey('notebook-body-0')),
          matching: find.byType(EditableText),
        ),
      );
      expect(heading.style.color, notebookColors[2]);
      expect(body.style.fontWeight, FontWeight.w700);
      await tester.tap(find.text('Save note'));
      await tester.pumpAndSettle();
      final restored = (await tester.runAsync(AppState.load))!;
      expect(restored.notebooks.single['createdAt'], '2026-12-02T09:00:00Z');
      final blocks = restored.notebooks.single['blocks'] as List;
      expect(blocks.single['color'], 2);
      expect(blocks.single['bold'], true);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      restored.api.close();
      restored.dispose();
      state.api.close();
      state.dispose();
    },
  );

  for (final language in ['rw', 'en', 'fr', 'sw']) {
    testWidgets(
      '$language notebook and editor fit a narrow phone with large text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.7;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final state = (await tester.runAsync(
          () => notesState(language: language),
        ))!;
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme('light'),
            home: NotebookPage(state: state),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('notebook-card:note-1')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('notebook-style-0')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        state.api.close();
        state.dispose();
      },
    );
  }
}
