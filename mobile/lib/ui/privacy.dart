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
          'Reading online shares basic connection information with our service.',
          'Summaries and translated stories are prepared by an external service. Your notes and reading history are not shared with it.',
          'Summaries and translated stories may contain mistakes. Check important details with the published lesson.',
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
