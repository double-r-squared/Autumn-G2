import 'autumn_models.dart';

class AutumnProfileField {
  final String label;
  final String value;

  const AutumnProfileField({required this.label, required this.value});
}

class AutumnProfile {
  final String name;
  final String? headline;
  final String? imageUrl;
  final String? location;
  final String? about;
  final List<String> experience;
  final List<String> education;
  final List<String> highlights;
  final List<String> links;
  final List<AutumnProfileField> extras;

  const AutumnProfile({
    required this.name,
    this.headline,
    this.imageUrl,
    this.location,
    this.about,
    this.experience = const <String>[],
    this.education = const <String>[],
    this.highlights = const <String>[],
    this.links = const <String>[],
    this.extras = const <AutumnProfileField>[],
  });

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final runes = parts.first.runes.toList();
      return String.fromCharCodes(runes.take(1)).toUpperCase();
    }
    final first = String.fromCharCodes(parts.first.runes.take(1));
    final last = String.fromCharCodes(parts.last.runes.take(1));
    return '$first$last'.toUpperCase();
  }
}

/// Maps a flat Autumn person row (fields from a task schema) onto the
/// profile layout template. Field aliases let different schema column names
/// slot into the same UI without changing the layout code.
class AutumnProfileSchema {
  AutumnProfileSchema._();

  static const List<String> imageKeys = <String>[
    'image_url',
    'image',
    'headshot_url',
    'headshot',
    'avatar_url',
    'avatar',
    'photo_url',
    'photo',
    'profile_image_url',
    'profile_image',
    'picture',
  ];

  static const List<String> headlineKeys = <String>[
    'headline',
    'role',
    'tagline',
    'subtitle',
  ];

  static const List<String> locationKeys = <String>[
    'location',
    'based_in',
    'city',
  ];

  static const List<String> aboutKeys = <String>[
    'about',
    'summary',
    'bio',
    'overview',
  ];

  static const List<String> experienceKeys = <String>[
    'experience',
    'work_experience',
    'roles',
    'career',
  ];

  static const List<String> educationKeys = <String>[
    'education',
    'schools',
  ];

  static const List<String> highlightKeys = <String>[
    'notes',
    'highlights',
    'achievements',
  ];

  static const List<String> linkKeys = <String>[
    'links',
    'profiles',
    'social_links',
    'websites',
    'urls',
  ];

  static const List<String> _hiddenKeys = <String>[
    'name',
    'full_name',
    'person',
    'title',
    'image_url',
    'image',
    'headshot_url',
    'headshot',
    'avatar_url',
    'avatar',
    'photo_url',
    'photo',
    'profile_image_url',
    'profile_image',
    'picture',
    'website',
    'domain',
    'source',
    'sources',
  ];

  static AutumnProfile? tryParse(AutumnRow row, {String? outputKind}) {
    final kind = outputKind?.trim().toLowerCase();
    if (kind == 'company' || kind == 'research') return null;

    final hasHeadline = _find(row, headlineKeys) != null;
    final hasImage = _find(row, imageKeys) != null;
    final hasSections =
        _find(row, experienceKeys) != null ||
        _find(row, educationKeys) != null ||
        _find(row, highlightKeys) != null ||
        _find(row, linkKeys) != null;
    if (kind != 'person' && !hasImage && !hasHeadline && !hasSections) {
      return null;
    }

    final name = row.title.trim();
    if (name.isEmpty) return null;

    final imageCell = _find(row, imageKeys);
    final headlineCell = _find(row, headlineKeys) ??
        _findValue(row, 'title', exclude: name);
    final locationCell = _find(row, locationKeys);
    final aboutCell = _find(row, aboutKeys) ??
        _find(row, const <String>['description']);
    final experienceCell = _find(row, experienceKeys);
    final educationCell = _find(row, educationKeys);
    final highlightCell = _find(row, highlightKeys);
    final linkCell = _find(row, linkKeys);

    final consumed = <String>{
      for (final key in <String>[
        ...imageKeys,
        ...headlineKeys,
        ...locationKeys,
        ...aboutKeys,
        ...experienceKeys,
        ...educationKeys,
        ...highlightKeys,
        ...linkKeys,
        'description',
        'title',
      ])
        _normalize(key),
      for (final key in _hiddenKeys) _normalize(key),
    };

    final extras = <AutumnProfileField>[];
    for (final entry in row.fields.entries) {
      final normalized = _normalize(entry.key);
      if (consumed.contains(normalized)) continue;
      final value = entry.value.value.trim();
      if (value.isEmpty) continue;
      extras.add(
        AutumnProfileField(
          label: _humanize(entry.key),
          value: value,
        ),
      );
    }

    return AutumnProfile(
      name: name,
      headline: _clean(headlineCell?.value.value),
      imageUrl: _clean(imageCell?.value.value),
      location: _clean(locationCell?.value.value),
      about: _clean(aboutCell?.value.value),
      experience: _listValues(experienceCell?.value),
      education: _listValues(educationCell?.value),
      highlights: _listValues(highlightCell?.value),
      links: _listValues(linkCell?.value),
      extras: extras,
    );
  }

  static MapEntry<String, AutumnCell>? _find(
    AutumnRow row,
    List<String> aliases,
  ) {
    final wanted = aliases.map(_normalize).toSet();
    for (final entry in row.fields.entries) {
      if (wanted.contains(_normalize(entry.key))) {
        final value = entry.value.value.trim();
        if (value.isNotEmpty || _listValues(entry.value).isNotEmpty) {
          return entry;
        }
      }
    }
    return null;
  }

  static MapEntry<String, AutumnCell>? _findValue(
    AutumnRow row,
    String key, {
    required String exclude,
  }) {
    final wanted = _normalize(key);
    for (final entry in row.fields.entries) {
      if (_normalize(entry.key) == wanted) {
        final value = entry.value.value.trim();
        if (value.isNotEmpty && value != exclude) return entry;
      }
    }
    return null;
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  }

  static List<String> _listValues(AutumnCell? cell) {
    if (cell == null) return const <String>[];
    final raw = cell.rawValue;
    if (raw is List) {
      return raw
          .map(stringify)
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toList();
    }
    final text = cell.value.trim();
    if (text.isEmpty) return const <String>[];
    return text
        .split(RegExp(r'\r?\n'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
  }

  static String _normalize(String key) =>
      key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static String _humanize(String key) {
    final spaced = key.replaceAll(RegExp(r'[_-]+'), ' ').trim();
    if (spaced.isEmpty) return key;
    return spaced
        .split(RegExp(r'\s+'))
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }
}
