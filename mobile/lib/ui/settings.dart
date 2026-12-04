import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../data/app_fonts.dart';
import '../data/bible_selection.dart';
import '../state/app_state.dart';
import 'common.dart';
import '../data/sabbath.dart';
import 'help.dart';
import 'privacy.dart';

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
            style: TextStyle(
              fontFamily: headingFont(context),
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
                '${state.t('Reading follows the selected app language.')}\n${state.t('Hymns use {language}.', {'language': languageNames[state.hymnLanguage]!})}',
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
                  DropdownButtonFormField<String>(
                    key: ValueKey('app-font:${state.appFont}'),
                    initialValue: state.appFont,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: state.t('App font')),
                    items: [
                      for (final font in appFonts)
                        DropdownMenuItem(
                          value: font.id,
                          child: Text(
                            state.t(font.label),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontFamily: font.family),
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) state.setAppFont(value);
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    state.t('Applies to all app text.'),
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 20),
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
                  Text(state.t('Line spacing')),
                  Slider(
                    value: state.lineSpacing,
                    min: 1.3,
                    max: 2.4,
                    onChanged: state.setLineSpacing,
                  ),
                  if (state.appFont == 'system')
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
          _AppearancePicker(state: state),
          SectionHeading(state.t('Sabbath reminders')),
          StatefulBuilder(
            builder: (context, update) => SwitchListTile(
              title: Text(state.t('Sabbath reminders')),
              subtitle: Text(
                state.t(
                  'Remind me at sunset. Open the app regularly to refresh upcoming reminders.',
                ),
              ),
              value: state.storage.getBool('sabbathReminders') ?? false,
              onChanged: (enabled) async {
                try {
                  final allowed = await enableSabbathReminders(state, enabled);
                  if (context.mounted) {
                    update(() {});
                    if (enabled && !allowed) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            state.t(
                              'Allow notifications in your device settings.',
                            ),
                          ),
                        ),
                      );
                    }
                  }
                } catch (_) {
                  if (context.mounted) {
                    update(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          state.t(
                            'Some content is unavailable. Please try again shortly.',
                          ),
                        ),
                      ),
                    );
                  }
                }
              },
            ),
          ),
          SectionHeading(state.t('On this device')),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.auto_delete_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    state.t(
                      'Reading history clears automatically after 2 days.',
                    ),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    state.t(
                      'Bookmarks, notes and reading progress stay until you remove them.',
                    ),
                    style: TextStyle(
                      height: 1.6,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: state.history.isEmpty
                        ? null
                        : () async {
                            await state.clearHistory();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(state.t('History cleared')),
                                ),
                              );
                            }
                          },
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: Text(state.t('Clear reading history')),
                  ),
                ],
              ),
            ),
          ),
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
          Card(
            child: ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text(state.t('Privacy')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PrivacyPage(state: state),
                ),
              ),
            ),
          ),
          SectionHeading(state.t('Help & support')),
          Card(
            child: ListTile(
              leading: const Icon(Icons.help_outline_rounded),
              title: Text(state.t('Help & support')),
              subtitle: Text(state.t('Contact us')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => HelpPage(state: state)),
              ),
            ),
          ),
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
          TextButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'SabbathLight',
            ),
            child: Text(state.t('Font licenses')),
          ),
          const Text('SabbathLight · 1.6.0', style: TextStyle(fontSize: 13)),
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

class _AppearancePicker extends StatelessWidget {
  const _AppearancePicker({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 12,
    children: [
      for (final option in [
        ('light', 'Light', const Color(0xFFFAF7F2), const Color(0xFF7B2836)),
        ('sepia', 'Sepia', const Color(0xFFF0E3CF), const Color(0xFF795A40)),
        ('dark', 'Dark', const Color(0xFF242024), const Color(0xFFF3B2BA)),
      ])
        Semantics(
          selected: state.appearance == option.$1,
          button: true,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => state.setAppearance(option.$1),
              child: SizedBox(
                width: 100,
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      height: 100,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: option.$3,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            state.appearance == option.$1
                                ? Icons.check_circle_rounded
                                : Icons.menu_book_rounded,
                            color: option.$4,
                            size: 24,
                          ),
                          const Spacer(),
                          Container(
                            height: 5,
                            width: 46,
                            decoration: BoxDecoration(
                              color: option.$4.withValues(alpha: .6),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Container(
                            height: 5,
                            width: 32,
                            decoration: BoxDecoration(
                              color: option.$4.withValues(alpha: .25),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        state.t(option.$2),
                        style: TextStyle(
                          fontWeight: state.appearance == option.$1
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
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
            SectionHeading(
              item.containsKey('verseCount')
                  ? bibleDisplayName(item)
                  : field(item, 'name'),
            ),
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
