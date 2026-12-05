import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../state/ads_controller.dart';
import 'common.dart';
import 'sources.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(state.t('Privacy'))),
    body: ListView(
      padding: pagePadding,
      children: [
        for (final message in const [
          'Notes, bookmarks, highlights and reading progress are stored on this device. Reading history clears after 2 days.',
          'Online reading connects to our content server, which receives connection information such as your IP address.',
          'AI summaries and translated stories use published study text sent to an AI service. Your notebooks and reading history are not sent to that service.',
          'AI text can contain mistakes. Check important details with the published lesson and a trusted reader of the language.',
          'Sharing sends the selected text to the app or service you choose.',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Text(state.t(message), style: readingStyle(state)),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Text(
            AdsController.deviceTestBuild
                ? 'This is a sample-ad test build. If you enable sample banners, Google’s advertising service receives connection and device information to deliver sample ads. Your notes and reading history are not sent. Sample ads earn no revenue. You can turn them off in Settings.'
                : state.t('Advertising is currently disabled.'),
            style: readingStyle(state),
          ),
        ),
        const Divider(height: 32),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(state.t('Sources & licensing')),
          children: [
            ListTile(
              title: Text(state.t('Sources & licensing')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => SourcesPage(state: state),
                ),
              ),
            ),
            ListTile(
              title: Text(state.t('Font licenses')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'SabbathLight',
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
