import 'autumn_models.dart';
import 'autumn_schema.dart';

String autumnFieldLabel(String key) {
  final trimmed = key.trim();
  if (trimmed.isEmpty) return key;
  var label = trimmed.replaceFirst(
    RegExp(r'^(?:rule|rules)[_-]+', caseSensitive: false),
    '',
  );
  label = label
      .replaceAll(RegExp(r'[_-]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (label.isEmpty) return trimmed;
  return '${label[0].toUpperCase()}${label.substring(1)}';
}

bool isRuleFieldKey(String key) =>
    RegExp(r'^rule[_-]', caseSensitive: false).hasMatch(key.trim());

bool isRuleMatchValue(String value) => value.trim().toLowerCase() == 'match';

bool isRuleNotMatchValue(String value) {
  final normalized = value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s_-]+'), ' ');
  return normalized == 'not match' ||
      normalized == 'no match' ||
      normalized == 'not matched' ||
      normalized == 'mismatch' ||
      normalized == 'false';
}

bool isRuleUnclearValue(String value) {
  final normalized = value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s_-]+'), ' ');
  return normalized == 'unclear' ||
      normalized == 'unsure' ||
      normalized == 'not sure' ||
      normalized == 'uncertain' ||
      normalized == 'unknown' ||
      normalized == 'unverified' ||
      normalized == 'partial';
}

class AutumnScaffoldField {
  final String key;
  final String label;
  final String value;
  final String? source;
  final String? description;

  const AutumnScaffoldField({
    required this.key,
    required this.label,
    required this.value,
    this.source,
    this.description,
  });

  bool get isRule => isRuleFieldKey(key);
  bool get isRuleMatch => isRule && isRuleMatchValue(value);
  bool get isRuleNotMatch => isRule && isRuleNotMatchValue(value);
  bool get isRuleUnclear => isRule && isRuleUnclearValue(value);
}

/// Minimal presentation scaffold for any result row. High-level UI only needs
/// a title, an optional image, and an optional summary; every remaining field
/// stays in [fields] for explicit display. Schema metadata adds ordering and
/// naming without requiring a hardcoded per-schema model.
class AutumnEntryScaffold {
  final String title;
  final String? titleKey;
  final String? imageUrl;
  final AutumnScaffoldField? summary;
  final List<AutumnScaffoldField> fields;

  const AutumnEntryScaffold({
    required this.title,
    this.titleKey,
    this.imageUrl,
    this.summary,
    this.fields = const <AutumnScaffoldField>[],
  });

  factory AutumnEntryScaffold.fromRow(
    AutumnRow row, {
    String? outputKind,
    AutumnSchema? schema,
  }) {
    final keys = schema?.orderedKeys(row.fields.keys) ?? row.fields.keys.toList();
    final titleKey = schema?.titleKey(keys) ?? _defaultTitleKey(row);
    final titleValue = titleKey == null ? null : row.fields[titleKey]?.value.trim();
    final title = titleValue != null && titleValue.isNotEmpty
        ? titleValue
        : row.title.trim();

    String? imageKey;
    for (final key in keys) {
      final cell = row.fields[key];
      if (cell == null || cell.value.trim().isEmpty) continue;
      if (_isImageField(key, schema?.fields[key])) {
        imageKey = key;
        break;
      }
    }

    final fields = <AutumnScaffoldField>[];
    AutumnScaffoldField? summary;
    for (final key in keys) {
      if (key == titleKey || key == imageKey) continue;
      final cell = row.fields[key];
      if (cell == null) continue;
      final value = cell.value.trim();
      if (value.isEmpty) continue;
      final field = AutumnScaffoldField(
        key: key,
        label: autumnFieldLabel(key),
        value: value,
        source: cell.sourceId == null ? null : row.sources[cell.sourceId],
        description: schema?.fields[key]?.description,
      );
      fields.add(field);
      if (summary == null && _isSummaryKey(key)) summary = field;
    }

    final imageUrl =
        imageKey == null ? null : row.fields[imageKey]?.value.trim();
    return AutumnEntryScaffold(
      title: title.isEmpty ? row.title : title,
      titleKey: titleKey,
      imageUrl: imageUrl,
      summary: summary,
      fields: fields,
    );
  }

  static String? _defaultTitleKey(AutumnRow row) {
    const preferred = <String>['title', 'name', 'company', 'person', 'headline'];
    for (final key in preferred) {
      for (final entry in row.fields.entries) {
        if (entry.key.toLowerCase() == key &&
            entry.value.value.trim().isNotEmpty) {
          return entry.key;
        }
      }
    }
    for (final entry in row.fields.entries) {
      if (entry.value.value.trim().isNotEmpty) return entry.key;
    }
    return null;
  }

  static bool _isImageField(String key, AutumnFieldSchema? spec) {
    final type = spec?.type?.toLowerCase();
    if (type != null &&
        (type.contains('image') ||
            type.contains('logo') ||
            type.contains('photo') ||
            type.contains('headshot') ||
            type.contains('avatar'))) {
      return true;
    }
    final normalized = key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    const imageKeys = <String>{
      'image',
      'imageurl',
      'logo',
      'logourl',
      'logoimage',
      'logoimageurl',
      'companylogo',
      'companylogourl',
      'brandlogo',
      'brandlogourl',
      'icon',
      'iconurl',
      'headshot',
      'headshoturl',
      'avatar',
      'avatarurl',
      'photo',
      'photourl',
      'picture',
      'profileimage',
      'profileimageurl',
    };
    return imageKeys.contains(normalized);
  }

  static bool _isSummaryKey(String key) {
    final normalized = key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    const summaryKeys = <String>{
      'description',
      'summary',
      'about',
      'bio',
      'headline',
      'subtitle',
      'tagline',
      'role',
      'product',
    };
    return summaryKeys.contains(normalized);
  }
}
