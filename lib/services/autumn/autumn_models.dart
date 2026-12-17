import 'dart:convert';

class AutumnException implements Exception {
  final String message;

  const AutumnException(this.message);

  @override
  String toString() => message;
}

class AutumnCell {
  final String value;
  final String? sourceId;

  const AutumnCell(this.value, [this.sourceId]);

  factory AutumnCell.fromJson(Object? json) {
    if (json is Map && json.containsKey('value')) {
      return AutumnCell(
        stringify(json['value']),
        json['source_id']?.toString(),
      );
    }
    return AutumnCell(stringify(json));
  }
}

String stringify(Object? value) {
  if (value == null) return '';
  if (value is String) return value;
  if (value is List) return value.map(stringify).where((v) => v.isNotEmpty).join(', ');
  if (value is Map) return jsonEncode(value);
  return value.toString();
}

class AutumnRow {
  final Map<String, AutumnCell> fields;
  final Map<String, String> sources;

  const AutumnRow(this.fields, this.sources);

  factory AutumnRow.fromJson(Map<String, dynamic> json) {
    final fields = <String, AutumnCell>{};
    final sources = <String, String>{};

    for (final entry in json.entries) {
      if (entry.key == '_sources' && entry.value is Map) {
        for (final source in (entry.value as Map).entries) {
          sources[source.key.toString()] = stringify(source.value);
        }
      } else if (!entry.key.startsWith('_')) {
        fields[entry.key] = AutumnCell.fromJson(entry.value);
      }
    }

    return AutumnRow(fields, sources);
  }

  List<MapEntry<String, AutumnCell>> get columns => fields.entries.toList();

  String get title {
    const preferred = ['title', 'name', 'company', 'person', 'headline'];
    for (final key in preferred) {
      for (final entry in fields.entries) {
        if (entry.key.toLowerCase() == key && entry.value.value.isNotEmpty) {
          return entry.value.value;
        }
      }
    }
    for (final cell in fields.values) {
      if (cell.value.isNotEmpty) return cell.value;
    }
    return 'Untitled';
  }
}

class AutumnTask {
  final String id;
  final String state;
  final bool done;
  final String? message;
  final int rowCount;

  const AutumnTask({
    required this.id,
    required this.state,
    required this.done,
    this.message,
    this.rowCount = 0,
  });

  factory AutumnTask.fromJson(Map<String, dynamic> json) {
    final progress = json['progress'];
    return AutumnTask(
      id: (json['task_id'] ?? json['id'] ?? '').toString(),
      state: (json['state'] ?? json['status'] ?? 'unknown').toString(),
      done: json['done'] == true,
      message: json['message']?.toString(),
      rowCount: progress is Map ? (progress['rows'] as num?)?.toInt() ?? 0 : 0,
    );
  }

  bool get failed => state == 'failed' || state == 'canceled';
  bool get needsInput => state == 'input-required';
}
