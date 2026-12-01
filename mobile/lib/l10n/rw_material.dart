import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

// Flutter's bundled Material/Cupertino catalogues do not include rw. These
// overrides cover the framework controls used by this app. No date picker or
// currency formatter is used; published dates come from the translated API.
class RwMaterial extends DefaultMaterialLocalizations {
  const RwMaterial();
  @override
  String get backButtonTooltip => 'Subira inyuma';
  @override
  String get closeButtonTooltip => 'Funga';
  @override
  String get cancelButtonLabel => 'Reka';
  @override
  String get okButtonLabel => 'Yego';
  @override
  String get copyButtonLabel => 'Koporora';
  @override
  String get pasteButtonLabel => 'Shyiraho ibyo wakoporoye';
  @override
  String get cutButtonLabel => 'Kata';
  @override
  String get selectAllButtonLabel => 'Hitamo byose';
  @override
  String get modalBarrierDismissLabel => 'Funga';
  @override
  String get moreButtonTooltip => 'Ibindi';
  @override
  String get searchFieldLabel => 'Shakisha';
  @override
  String get nextPageTooltip => 'Ipaji ikurikira';
  @override
  String get previousPageTooltip => 'Ipaji ibanza';
  @override
  String get showMenuTooltip => 'Erekana ibikubiyemo';
  @override
  String get deleteButtonTooltip => 'Siba';
}

class RwMaterialDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const RwMaterialDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'rw';
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const RwMaterial());
  @override
  bool shouldReload(RwMaterialDelegate old) => false;
}

class RwCupertino extends DefaultCupertinoLocalizations {
  const RwCupertino();
  @override
  String get copyButtonLabel => 'Koporora';
  @override
  String get pasteButtonLabel => 'Shyiraho ibyo wakoporoye';
  @override
  String get cutButtonLabel => 'Kata';
  @override
  String get selectAllButtonLabel => 'Hitamo byose';
  @override
  String get modalBarrierDismissLabel => 'Funga';
}

class RwCupertinoDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const RwCupertinoDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'rw';
  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture(const RwCupertino());
  @override
  bool shouldReload(RwCupertinoDelegate old) => false;
}
