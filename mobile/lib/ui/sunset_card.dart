import 'dart:async';
import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'sabbath_welcome.dart';
import 'worship_art.dart';
import '../data/sabbath.dart';

class SunsetCard extends StatefulWidget {
  const SunsetCard({super.key, required this.state, this.now});
  final AppState state;
  final DateTime Function()? now;

  @override
  State<SunsetCard> createState() => _SunsetCardState();
}

class _SunsetCardState extends State<SunsetCard> with WidgetsBindingObserver {
  static const towns = {
    'kigali': 'Kigali',
    'huye': 'Huye',
    'musanze': 'Musanze',
    'rubavu': 'Rubavu',
    'rusizi': 'Rusizi',
    'nyagatare': 'Nyagatare',
    'rwamagana': 'Rwamagana',
  };
  late String town;
  Timer? timer;
  DateTime? windowEnd;
  int revision = 0;
  DateTime get now => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final stored = widget.state.storage.getString('town');
    town = towns.containsKey(stored) ? stored! : 'kigali';
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() {
        if (windowEnd != null && !windowEnd!.isAfter(now)) {
          widget.state.api.invalidate('/api/sunset', {'town': town});
          windowEnd = null;
          revision++;
        }
      });
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        windowEnd != null &&
        !windowEnd!.isAfter(now)) {
      widget.state.api.invalidate('/api/sunset', {'town': town});
      setState(() {
        windowEnd = null;
        revision++;
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final day = now.toUtc().add(const Duration(hours: 2));
    return Container(
      key: const ValueKey('sunset-panel'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? [const Color(0xFF342B38), const Color(0xFF29232E)]
              : [const Color(0xFFF2E5D8), const Color(0xFFFAF0E5)],
        ),
      ),
      child: RequestView(
        state: state,
        cacheKey:
            '${state.server}:sunset:$town:${day.year}-${day.month}-${day.day}:$revision',
        load: () => state.api.get('/api/sunset', {'town': town}),
        builder: (data) {
          windowEnd = DateTime.tryParse(field(data, 'ends'));
          if (isSabbath(data, now)) {
            return SabbathPhoto(state: state, height: 300);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.t('Sunset in Rwanda'),
                        style: TextStyle(
                          fontSize: 20,
                          fontFamily: headingFont(context),
                          height: 1.3,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: state.t('Choose a town'),
                      initialValue: town,
                      onSelected: (value) {
                        setState(() => town = value);
                        state.storage.setString('town', value).then((_) async {
                          try {
                            await scheduleSabbathReminders(state);
                          } catch (_) {}
                        });
                      },
                      itemBuilder: (_) => [
                        for (final entry in towns.entries)
                          CheckedPopupMenuItem(
                            value: entry.key,
                            checked: town == entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 14,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 16,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              towns[town]!,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Icon(Icons.expand_more_rounded, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 78, child: SabbathLandscape()),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final begin = _SunsetTime(
                          state: state,
                          label: 'Sabbath begins',
                          value: field(data, 'begins'),
                          icon: Icons.wb_twilight_rounded,
                        );
                        final end = _SunsetTime(
                          state: state,
                          label: 'Sabbath ends',
                          value: field(data, 'ends'),
                          icon: Icons.nights_stay_outlined,
                        );
                        if (constraints.maxWidth < 280 ||
                            MediaQuery.textScalerOf(context).scale(16) > 21) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [begin, const SizedBox(height: 20), end],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: begin),
                            const SizedBox(width: 16),
                            Expanded(child: end),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    Text(
                      state.t(
                        'Estimated sunset for the selected town. Local conditions may vary.',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SunsetTime extends StatelessWidget {
  const _SunsetTime({
    required this.state,
    required this.label,
    required this.value,
    required this.icon,
  });
  final AppState state;
  final String label, value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final date = DateTime.tryParse(
      value,
    )?.toUtc().add(const Duration(hours: 2));
    final clock = date == null
        ? '—'
        : '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: colors.primary),
        const SizedBox(height: 8),
        Text(
          state.t(label),
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          clock,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w500,
            letterSpacing: -1,
            color: colors.onSurface,
          ),
        ),
        if (date != null)
          Text(
            state.language == 'rw'
                ? '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}'
                : MaterialLocalizations.of(context).formatMediumDate(date),
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: colors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
