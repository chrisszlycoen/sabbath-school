import 'package:flutter/material.dart';
import '../data/app_fonts.dart';
import '../state/app_state.dart';
import '../state/ads_controller.dart';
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
          if (AdsController.deviceTestBuild) ...[
            const SectionHeading('Sample-ad test build'),
            StatefulBuilder(
              builder: (context, update) => SwitchListTile(
                title: const Text('Google sample banners'),
                subtitle: const Text(
                  'Automatic below English/French book pages only. No advertising revenue.',
                ),
                value: AdsController.deviceSamplesAccepted,
                onChanged: (enabled) async {
                  AdsController.acceptDeviceSamples(enabled);
                  await state.storage.setBool(
                    'sampleAdsTestConsent:v1',
                    enabled,
                  );
                  if (context.mounted) update(() {});
                },
              ),
            ),
          ],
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
          const SizedBox(height: 24),
          const Text('SabbathLight · 1.6.1', style: TextStyle(fontSize: 13)),
        ],
      ),
    ),
  );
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

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(state.t('About'))),
    body: ListView(
      padding: pagePadding,
      children: [
        Text(
          'RCA SDA',
          style: TextStyle(fontFamily: headingFont(context), fontSize: 30),
        ),
        const SizedBox(height: 8),
        const Text('1.3.1', style: TextStyle(fontSize: 13)),
        const SizedBox(height: 20),
        Text(
          state.t(
            'An independent community app for Bible reading, hymns and Sabbath School.',
          ),
          style: const TextStyle(fontSize: 17, height: 1.6),
        ),
        const SizedBox(height: 24),
        const Text(
          'Adult Bible Study Guide\n© General Conference of Seventh-day Adventists',
          style: TextStyle(fontSize: 13, height: 1.6),
        ),
        TextButton(
          onPressed: () => openPublishedLink('https://absg.adventist.org/'),
          child: const Text('Adult Bible Study Guide'),
        ),
      ],
    ),
  );
}
