import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
export 'app_theme.dart' show headingFont;

const pagePadding = EdgeInsets.fromLTRB(20, 12, 20, 28);

class RequestView extends StatefulWidget {
  const RequestView({
    super.key,
    required this.load,
    required this.cacheKey,
    required this.state,
    required this.builder,
  });
  final Future<Json> Function() load;
  final String cacheKey;
  final AppState state;
  final Widget Function(Json data) builder;
  @override
  State<RequestView> createState() => _RequestViewState();
}

class _RequestViewState extends State<RequestView> {
  late Future<Json> future;
  @override
  void initState() {
    super.initState();
    future = widget.load();
  }

  @override
  void didUpdateWidget(RequestView old) {
    super.didUpdateWidget(old);
    if (old.cacheKey != widget.cacheKey) future = widget.load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 20),
                Text(widget.state.t('Loading…')),
              ],
            ),
          ),
        );
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return EmptyReading(
          state: widget.state,
          messageKey:
              snapshot.error is ApiFailure &&
                  (snapshot.error as ApiFailure).code == 'CONTENT_UNPUBLISHED'
              ? 'The publisher has not released this reading yet.'
              : snapshot.error is ApiFailure &&
                    (snapshot.error as ApiFailure).code.startsWith('AI_')
              ? 'AI study tools are unavailable. Please try again shortly.'
              : null,
          onRetry:
              snapshot.error is ApiFailure &&
                  (snapshot.error as ApiFailure).code == 'CONTENT_UNPUBLISHED'
              ? null
              : () => setState(() => future = widget.load()),
        );
      }
      return widget.builder(snapshot.data!);
    },
  );
}

class EmptyReading extends StatelessWidget {
  const EmptyReading({
    super.key,
    required this.state,
    this.onRetry,
    this.messageKey,
  });
  final AppState state;
  final VoidCallback? onRetry;
  final String? messageKey;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(28),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            messageKey == null
                ? Icons.wifi_off_rounded
                : Icons.event_note_rounded,
            size: 36,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            state.t(
              messageKey ??
                  'Some content is unavailable. Please try again shortly.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, height: 1.6),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(state.t('Try again')),
            ),
          ],
        ],
      ),
    ),
  );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 14),
    child: Text(
      text,
      style: TextStyle(
        fontFamily: headingFont(context),
        fontSize: 24,
        height: 1.35,
      ),
    ),
  );
}

class SourceNote extends StatelessWidget {
  const SourceNote({
    super.key,
    required this.state,
    required this.data,
    this.extra = '',
  });
  final AppState state;
  final Json data;
  final String extra;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            state.t('Sources & licensing'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (data['verificationStatus'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                state.t(switch (field(data, 'verificationStatus')) {
                  'VERIFIED' => 'Verified',
                  'UNAVAILABLE' => 'This edition is not available yet.',
                  _ => 'Pending verification',
                }),
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          for (final key in ['copyright', 'license', 'availabilityNote'])
            if (field(data, key).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  field(data, key),
                  style: const TextStyle(fontSize: 13, height: 1.6),
                ),
              ),
          if (extra.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                extra,
                style: const TextStyle(fontSize: 13, height: 1.6),
              ),
            ),
        ],
      ),
    ),
  );
}

Future<void> openPublishedLink(String value) async {
  final uri = Uri.tryParse(value);
  if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

TextStyle readingStyle(AppState state, {Color? color}) => TextStyle(
  fontFamily: state.fontFamily ?? (state.serif ? 'serif' : null),
  fontSize: state.readerSize,
  height: state.lineSpacing,
  color: color,
);

void chooseLanguage(BuildContext context, AppState state) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeading(state.t('Choose your language')),
              for (final entry in languageNames.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(entry.value),
                  trailing: state.language == entry.key
                      ? const Icon(Icons.check_circle_rounded)
                      : null,
                  onTap: () {
                    state.setLanguage(entry.key);
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ),
    );
