import 'package:flutter/material.dart';
import '../data/city_catalogue.dart';
import '../data/sabbath.dart';
import '../state/app_state.dart';
import 'common.dart';

Future<SabbathCity?> chooseSabbathCity(
  BuildContext context,
  AppState state,
) async {
  final city = await showModalBottomSheet<SabbathCity>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: FractionallySizedBox(
        heightFactor: .92,
        child: _CityPicker(state: state),
      ),
    ),
  );
  if (city == null || city.id == state.sabbathCity?.id) return city;
  final reminders = state.storage.getBool('sabbathReminders') == true;
  if (reminders) {
    await enableSabbathReminders(state, false);
  }
  await state.setSabbathCity(city);
  if (reminders) {
    try {
      await enableSabbathReminders(state, true);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              state.t('Reminders could not be refreshed. Please try again.'),
            ),
          ),
        );
      }
    }
  }
  return city;
}

class _CityPicker extends StatefulWidget {
  const _CityPicker({required this.state});
  final AppState state;
  @override
  State<_CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<_CityPicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final results = state.cities.search(query);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  state.t('Choose a city'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: state.t('Close'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: TextField(
            autofocus: false,
            decoration: InputDecoration(
              labelText: state.t('Search by city or country'),
              prefixIcon: const Icon(Icons.search_rounded),
            ),
            onChanged: (value) => setState(() => query = value),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: (results.isEmpty ? 1 : results.length) + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                  child: Text(
                    state.t(
                      'Choose your city or a nearby town. Times use the selected city’s time zone.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                );
              }
              if (index == (results.isEmpty ? 1 : results.length) + 1) {
                return SafeArea(
                  top: false,
                  child: TextButton(
                    onPressed: () =>
                        openPublishedLink('https://www.geonames.org/'),
                    child: Text(state.t('City names: GeoNames (CC BY 4.0)')),
                  ),
                );
              }
              if (results.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    state.t('No matching cities. Try a nearby town.'),
                  ),
                );
              }
              final city = results[index - 1];
              return ListTile(
                leading: const Icon(Icons.place_outlined),
                title: Text(city.name),
                subtitle: Text(city.subtitle),
                trailing: city.id == state.sabbathCity?.id
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(context, city),
              );
            },
          ),
        ),
      ],
    );
  }
}
