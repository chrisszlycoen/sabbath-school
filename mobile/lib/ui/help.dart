import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../state/app_state.dart';
import 'common.dart';

final supportEmail = Uri(
  scheme: 'mailto',
  path: 'uhiriwechrisostom0@gmail.com',
  query: 'subject=${Uri.encodeComponent('SabbathLight support')}',
);
final supportWhatsApp = Uri.https('wa.me', '/250786887313');

class HelpPage extends StatefulWidget {
  const HelpPage({super.key, required this.state, this.launchContact});
  final AppState state;
  final Future<bool> Function(Uri)? launchContact;

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  bool opening = false;

  Future<void> contact(Uri destination) async {
    if (opening) return;
    setState(() => opening = true);
    var opened = false;
    try {
      opened =
          await (widget.launchContact?.call(destination) ??
              launchUrl(destination, mode: LaunchMode.externalApplication));
    } catch (_) {
      // Keep contact details and platform error messages out of the page.
    }
    if (!mounted) return;
    setState(() => opening = false);
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.state.t(
              'Could not open this contact option. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return Scaffold(
      appBar: AppBar(title: Text(state.t('Help & support'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: pagePadding,
            children: [
              const SizedBox(height: 16),
              Icon(
                Icons.help_outline_rounded,
                size: 48,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 20),
              Text(
                state.t('How can we help?'),
                style: TextStyle(
                  fontFamily: headingFont(context),
                  fontSize: 30,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                state.t(
                  'Need help with SabbathLight? Choose a way to contact us.',
                ),
                style: const TextStyle(fontSize: 16, height: 1.6),
              ),
              const SizedBox(height: 24),
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(20),
                  leading: const Icon(Icons.mail_outline_rounded),
                  title: Text(state.t('Email us')),
                  subtitle: Text(
                    state.t('Send a question or report a problem.'),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded),
                  onTap: opening ? null : () => contact(supportEmail),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(20),
                  leading: const Icon(Icons.chat_bubble_outline_rounded),
                  title: Text(state.t('Chat on WhatsApp')),
                  subtitle: Text(state.t('Start a WhatsApp conversation.')),
                  trailing: const Icon(Icons.open_in_new_rounded),
                  onTap: opening ? null : () => contact(supportWhatsApp),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
