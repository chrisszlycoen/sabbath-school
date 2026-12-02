import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AppFontOption {
  const AppFontOption(this.id, this.label, this.family);
  final String id, label;
  final String? family;
}

const appFonts = [
  AppFontOption('system', 'Default', null),
  AppFontOption('classic', 'Classic', 'RcaLora'),
  AppFontOption('modern', 'Modern', 'RcaMontserrat'),
  AppFontOption('handwritten', 'Handwritten', 'RcaCaveat'),
  AppFontOption('typewriter', 'Typewriter', 'RcaRobotoMono'),
  AppFontOption('poppins', 'Poppins', 'RcaPoppins'),
  AppFontOption('cool-jazz', 'Cool Jazz', 'RcaCoolJazz'),
];

AppFontOption appFontOption(String id) =>
    appFonts.firstWhere((font) => font.id == id, orElse: () => appFonts.first);

bool _registered = false;
void registerFontLicenses() {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    for (final name in [
      'Lora',
      'Montserrat',
      'Caveat',
      'RobotoMono',
      'Poppins',
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('assets/fonts/$name-OFL.txt'));
    }
    yield LicenseEntryWithLineBreaks([
      'Cool Jazz',
    ], await rootBundle.loadString('assets/fonts/CoolJazz-Copyright.txt'));
  });
}
