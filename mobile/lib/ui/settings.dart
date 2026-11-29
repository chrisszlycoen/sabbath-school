import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: Text(state.t('Settings'))),
      body: ListView(
        padding: pagePadding,
        children: [
          Text(
            state.t('Make yourself at home'),
            style: const TextStyle(
              fontFamily: 'serif',
              fontSize: 30,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            state.t('Set up a comfortable reading experience.'),
            style: const TextStyle(fontSize: 16, height: 1.6),
          ),
          SectionHeading(state.t('Language')),
          Card(
            child: ListTile(
              minVerticalPadding: 18,
              leading: const Icon(Icons.language_rounded),
              title: Text(languageNames[state.language]!),
              subtitle: Text(
                state.t(
                  'The app language does not change the published Bible edition.',
                ),
              ),
              onTap: () => chooseLanguage(context, state),
            ),
          ),
          SectionHeading(state.t('Reading preferences')),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.t('Text size'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: state.t('Decrease text size'),
                        onPressed: state.readerSize > 16
                            ? () => state.setSize(state.readerSize - 1)
                            : null,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Expanded(
                        child: Slider(
                          semanticFormatterCallback: (n) => '${n.round()}',
                          value: state.readerSize,
                          min: 16,
                          max: 32,
                          divisions: 16,
                          label: '${state.readerSize.round()}',
                          onChanged: state.setSize,
                        ),
                      ),
                      IconButton(
                        tooltip: state.t('Increase text size'),
                        onPressed: state.readerSize < 32
                            ? () => state.setSize(state.readerSize + 1)
                            : null,
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 10,
                    children: [
                      ChoiceChip(
                        label: Text(state.t('Literary')),
                        selected: state.serif,
                        onSelected: (_) => state.setSerif(true),
                      ),
                      ChoiceChip(
                        label: Text(state.t('Clean')),
                        selected: !state.serif,
                        onSelected: (_) => state.setSerif(false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    state.t('Reading preview'),
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    state.t('Take a moment to read, reflect and pray.'),
                    style: readingStyle(state),
                  ),
                ],
              ),
            ),
          ),
          SectionHeading(state.t('Appearance')),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              for (final value in [
                ('light', 'Light'),
                ('sepia', 'Sepia'),
                ('dark', 'Dark'),
              ])
                ChoiceChip(
                  label: Text(state.t(value.$2)),
                  selected: state.appearance == value.$1,
                  onSelected: (_) => state.setAppearance(value.$1),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(state.t('Saved on this device.')),
          if (const bool.fromEnvironment('ALLOW_BACKEND_OVERRIDE')) ...[
            SectionHeading(state.t('Server address')),
            OutlinedButton(
              onPressed: () => _server(context),
              child: Text(
                state.server.isEmpty
                    ? state.t('Connect to the server')
                    : state.server,
              ),
            ),
          ],
          SectionHeading(state.t('Sources & licensing')),
          Text(
            state.t(
              'Published texts keep their original wording and attribution.',
            ),
            style: const TextStyle(height: 1.7),
          ),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => SourcesPage(state: state),
              ),
            ),
            child: Text(state.t('Sources & licensing')),
          ),
          const SizedBox(height: 12),
          const Text('RCA SDA · 1.0.0', style: TextStyle(fontSize: 13)),
        ],
      ),
    ),
  );

  Future<void> _server(BuildContext context) async {
    final controller = TextEditingController(text: state.server);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(state.t('Server address')),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: state.t('Server address'),
            hintText: 'https://',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(state.t('Cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (ApiClient.validServer(controller.text.trim())) {
                Navigator.pop(context, controller.text.trim());
              }
            },
            child: Text(state.t('Save')),
          ),
        ],
      ),
    );
    if (result != null) await state.setServer(result);
    controller.dispose();
  }
}

class SourcesPage extends StatelessWidget {
  const SourcesPage({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(state.t('Sources & licensing'))),
    body: RequestView(
      state: state,
      cacheKey: '${state.server}:sources',
      load: () => state.api.catalogue(state.language),
      builder: (data) => ListView(
        padding: pagePadding,
        children: [
          Text(
            state.t(
              'Published texts keep their original wording and attribution.',
            ),
            style: const TextStyle(fontSize: 18, height: 1.6),
          ),
          for (final item in [
            ...records(data['translations']),
            ...records(data['collections']),
          ]) ...[
            SectionHeading(field(item, 'name')),
            SourceNote(state: state, data: item),
          ],
          SectionHeading(state.t('Sabbath School')),
          Text(
            state.t(
              'Published lessons in your language, direct from Adventech.',
            ),
            style: const TextStyle(height: 1.6),
          ),
          TextButton(
            onPressed: () => openPublishedLink('https://absg.adventist.org/'),
            child: const Text('Adult Bible Study Guide · Adventech'),
          ),
        ],
      ),
    ),
  );
}
