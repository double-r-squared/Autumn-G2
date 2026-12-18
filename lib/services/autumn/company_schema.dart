import 'autumn_models.dart';
import 'autumn_schema.dart';
import 'entry_scaffold.dart';

class AutumnCompany {
  final String name;
  final String? logoUrl;
  final String? location;
  final String? locationKey;
  final String? description;
  final String? subtitle;
  final String? subtitleKey;

  const AutumnCompany({
    required this.name,
    this.logoUrl,
    this.location,
    this.locationKey,
    this.description,
    this.subtitle,
    this.subtitleKey,
  });

  String get initials => initialsForName(name);
}

/// Maps company rows (or generic research rows used as companies) onto a
/// compact header. Company `logo_url` aliases mirror person image fields so
/// both entity types can share the same thumbnail/header layout.
class AutumnCompanySchema {
  AutumnCompanySchema._();

  static const List<String> nameKeys = <String>[
    'name',
    'title',
    'company',
    'person',
    'company_name',
    'full_name',
  ];

  static const List<String> logoKeys = <String>[
    'logo_url',
    'logo',
    'company_logo_url',
    'company_logo',
    'logo_image_url',
    'logo_image',
    'brand_logo_url',
    'brand_logo',
    'icon_url',
    'icon',
    'image_url',
    'image',
  ];

  static const List<String> locationKeys = <String>[
    'location',
    'headquarters',
    'hq',
    'based_in',
    'city',
  ];

  static const List<String> descriptionKeys = <String>[
    'description',
    'summary',
    'about',
    'product',
  ];

  static bool isLogoKey(String key) =>
      logoKeys.map(_normalize).contains(_normalize(key));

  static bool isNameKey(String key) =>
      nameKeys.map(_normalize).contains(_normalize(key));

  static AutumnCompany parse(
    AutumnRow row, {
    String? outputKind,
    AutumnSchema? schema,
  }) {
    final scaffold = AutumnEntryScaffold.fromRow(
      row,
      outputKind: outputKind,
      schema: schema,
    );
    final name = scaffold.title.trim().isEmpty ? 'Untitled' : scaffold.title.trim();
    AutumnScaffoldField? headerField;
    for (final field in scaffold.fields) {
      if (isLogoKey(field.key)) continue;
      final value = field.value.trim();
      if (value.isEmpty || value == name) continue;
      headerField = field;
      break;
    }
    final subtitle = headerField == null
        ? null
        : '${headerField.label}: ${oneLineText(headerField.value)}';
    final locationEntry = _lookupEntry(row, locationKeys);
    return AutumnCompany(
      name: name,
      logoUrl: _clean(scaffold.imageUrl ?? _lookup(row, logoKeys)),
      location: _clean(locationEntry?.value.value),
      locationKey: locationEntry?.key,
      description: _clean(_lookup(row, descriptionKeys)) ??
          _clean(scaffold.summary?.value) ??
          _fallbackDescription(scaffold, name),
      subtitle: subtitle,
      subtitleKey: headerField?.key,
    );
  }

  static String? _lookup(AutumnRow row, List<String> keys) =>
      _clean(_lookupEntry(row, keys)?.value.value);

  static MapEntry<String, AutumnCell>? _lookupEntry(
    AutumnRow row,
    List<String> keys,
  ) {
    final wanted = keys.map(_normalize).toSet();
    for (final entry in row.fields.entries) {
      if (!wanted.contains(_normalize(entry.key))) continue;
      final value = entry.value.value.trim();
      if (value.isNotEmpty) return entry;
    }
    return null;
  }

  static String? _fallbackDescription(
    AutumnEntryScaffold scaffold,
    String title,
  ) {
    for (final field in scaffold.fields) {
      if (isLogoKey(field.key)) continue;
      final value = field.value.trim();
      if (value.isEmpty || value == title) continue;
      return '${field.label}: ${oneLineText(value)}';
    }
    return null;
  }

  static String oneLineText(String value) =>
      value.replaceAll(RegExp(r'\s+'), ' ').trim();

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  }

  static String _normalize(String key) =>
      key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
}
