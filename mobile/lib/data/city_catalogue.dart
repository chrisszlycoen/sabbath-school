import 'dart:convert';
import 'package:flutter/services.dart';

class SabbathCity {
  SabbathCity({
    required this.id,
    required this.name,
    required this.asciiName,
    required this.country,
    required this.region,
    required this.timeZone,
  }) : searchKey = '$name $asciiName $region $country'.toLowerCase();
  final String id, name, asciiName, country, region, timeZone;
  String get subtitle => [if (region.isNotEmpty) region, country].join(', ');
  final String searchKey;
}

class CityCatalogue {
  CityCatalogue(this.cities)
    : byId = {for (final city in cities) city.id: city};
  final List<SabbathCity> cities;
  final Map<String, SabbathCity> byId;
  static Future<CityCatalogue>? _loaded;
  static Future<CityCatalogue> load() => _loaded ??= _load();
  static Future<CityCatalogue> _load() async {
    final data =
        jsonDecode(await rootBundle.loadString('assets/data/cities.json'))
            as Map;
    final countries = data['countries'] as Map;
    const legacy = {
      'kigali': 'Kigali',
      'huye': 'Huye',
      'musanze': 'Musanze',
      'rubavu': 'Rubavu',
      'rusizi': 'Rusizi',
      'nyagatare': 'Nyagatare',
      'rwamagana': 'Rwamagana',
    };
    final cities = <SabbathCity>[
      for (final entry in legacy.entries)
        SabbathCity(
          id: entry.key,
          name: entry.value,
          asciiName: entry.value,
          country: 'Rwanda',
          region: '',
          timeZone: 'Africa/Kigali',
        ),
    ];
    for (final row in data['cities'] as List) {
      if (row[3] == 'RW' && legacy.values.contains(row[1])) continue;
      cities.add(
        SabbathCity(
          id: '${row[0]}',
          name: '${row[1]}',
          asciiName: '${row[2]}',
          country: '${countries[row[3]] ?? row[3]}',
          region: '${row[4]}',
          timeZone: '${row[7]}',
        ),
      );
    }
    return CityCatalogue(cities);
  }

  List<SabbathCity> search(String value) {
    final query = value.trim().toLowerCase();
    if (query.isEmpty) return cities.take(30).toList();
    final tokens = query.split(RegExp(r'\s+'));
    final exact = <SabbathCity>[],
        prefix = <SabbathCity>[],
        other = <SabbathCity>[];
    for (final city in cities) {
      if (!tokens.every(city.searchKey.contains)) continue;
      final name = city.name.toLowerCase(),
          ascii = city.asciiName.toLowerCase();
      if (name == query || ascii == query) {
        exact.add(city);
      } else if (name.startsWith(query) || ascii.startsWith(query)) {
        prefix.add(city);
      } else {
        other.add(city);
      }
    }
    return [...exact, ...prefix, ...other].take(50).toList();
  }
}
