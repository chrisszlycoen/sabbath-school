import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'settings.dart';

const sourceNoticeKey = 'sourceNoticeSeen:v1';

Future<void> showSourceNotice(BuildContext context, AppState state) async {
  if (state.storage.getBool(sourceNoticeKey) == true || !context.mounted) {
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(state.t('Sources & licensing')),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            state.t(
              'Published texts and recordings belong to their respective publishers and rights holders.',
            ),
            style: const TextStyle(height: 1.6),
          ),
          const SizedBox(height: 12),
          Text(
            state.t(
              'Some supplied collections are awaiting editorial and permission review. Source details remain available in Settings.',
            ),
            style: const TextStyle(height: 1.6),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.push(
            dialog,
            MaterialPageRoute<void>(builder: (_) => SourcesPage(state: state)),
          ),
          child: Text(state.t('View sources')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog),
          child: Text(state.t('Continue')),
        ),
      ],
    ),
  );
  await state.storage.setBool(sourceNoticeKey, true);
}
