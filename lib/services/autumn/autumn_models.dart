import 'dart:convert';

import 'autumn_schema.dart';

String initialsForName(String name) {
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

class AutumnException implements Exception {
  final String message;

  const AutumnException(this.message);

  @override
  String toString() => message;
}

class AutumnCell {
  final String value;
  final String? sourceId;
  final Object? rawValue;

  const AutumnCell(this.value, [this.sourceId, this.rawValue]);

  factory AutumnCell.fromJson(Object? json) {
    if (json is Map && json.containsKey('value')) {
      final raw = json['value'];
      return AutumnCell(
        stringify(raw),
        json['source_id']?.toString(),
        raw,
      );
    }
    return AutumnCell(stringify(json), null, json);
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'value': rawValue ?? value,
      if (sourceId != null) 'source_id': sourceId,
    };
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

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      for (final entry in fields.entries) entry.key: entry.value.toJson(),
      if (sources.isNotEmpty) '_sources': Map<String, String>.from(sources),
    };
  }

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
  final String? name;
  final String state;
  final bool done;
  final String? message;
  final String? answer;
  final String? stage;
  final String? activity;
  final int rowCount;
  final int? progressTarget;
  final int? toolCalls;
  final int? creditsUsed;
  final int? queuePosition;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<String> prompts;
  final List<String> toolNames;
  final int? elapsedSeconds;

  const AutumnTask({
    required this.id,
    this.name,
    required this.state,
    required this.done,
    this.message,
    this.answer,
    this.stage,
    this.activity,
    this.rowCount = 0,
    this.progressTarget,
    this.toolCalls,
    this.creditsUsed,
    this.queuePosition,
    this.createdAt,
    this.updatedAt,
    this.prompts = const <String>[],
    this.toolNames = const <String>[],
    this.elapsedSeconds,
  });

  factory AutumnTask.fromJson(Map<String, dynamic> json) {
    final progress = json['progress'];
    final queue = json['queue'];
    int? asInt(Object? value) {
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value);
      return null;
    }

    final toolNames = <String>[];
    int? toolCount() {
      for (final key in const <String>[
        'tool_calls',
        'tool_count',
        'tools_used',
      ]) {
        final value = asInt(json[key]);
        if (value != null) return value;
        if (progress is Map) {
          final nested = asInt(progress[key]);
          if (nested != null) return nested;
        }
      }
      final events = json['events'];
      if (events is List) {
        var count = 0;
        for (final event in events) {
          if (event is! Map) continue;
          final type =
              (event['type'] ?? event['kind'] ?? event['event'] ?? '')
                  .toString()
                  .toLowerCase();
          if (!type.contains('tool')) continue;
          count++;
          final tool = event['tool']?.toString().trim();
          if (tool != null && tool.isNotEmpty && !toolNames.contains(tool)) {
            toolNames.add(tool);
          }
        }
        return count;
      }
      return null;
    }

    final parsedPrompts = <String>[];
    final spec = json['spec'];
    if (spec is Map) {
      final brief = spec['brief']?.toString().trim();
      if (brief != null && brief.isNotEmpty) parsedPrompts.add(brief);
    }
    final queued = json['queued_messages'];
    if (queued is List) {
      for (final item in queued) {
        if (item is! Map) continue;
        final state = item['state']?.toString().toLowerCase();
        if (state == 'dropped') continue;
        final text = item['text']?.toString().trim();
        if (text != null && text.isNotEmpty) parsedPrompts.add(text);
      }
    }

    final progressRows =
        progress is Map ? asInt(progress['rows']) : null;
    final queuePosition = asInt(json['queue_position']) ??
        (queue is Map ? asInt(queue['position']) : null);
    DateTime? parseDate(Object? value) {
      final raw = value?.toString().trim();
      if (raw == null || raw.isEmpty) return null;
      return DateTime.tryParse(raw);
    }

    return AutumnTask(
      id: (json['task_id'] ?? json['id'] ?? '').toString(),
      name: json['name']?.toString(),
      state: (json['state'] ?? json['status'] ?? 'unknown').toString(),
      done: json['done'] == true,
      message: json['message']?.toString(),
      answer: json['answer']?.toString(),
      stage: json['stage']?.toString(),
      activity: json['activity']?.toString(),
      rowCount:
          progressRows ?? asInt(json['output_count']) ?? asInt(json['rows']) ?? 0,
      progressTarget:
          progress is Map ? asInt(progress['target']) : null,
      toolCalls: toolCount(),
      creditsUsed: asInt(json['credits_used']),
      queuePosition: queuePosition,
      createdAt: parseDate(json['created_at']),
      updatedAt: parseDate(json['updated_at']),
      prompts: parsedPrompts,
      toolNames: toolNames,
      elapsedSeconds: asInt(json['elapsed_s']),
    );
  }

  String get statusLabel {
    String? clean(String? value) {
      final trimmed = value?.trim();
      return trimmed == null || trimmed.isEmpty ? null : trimmed;
    }

    String title(String value) {
      final spaced = value.replaceAll(RegExp(r'[_-]+'), ' ').trim();
      if (spaced.isEmpty) return value;
      return '${spaced[0].toUpperCase()}${spaced.substring(1)}';
    }

    final position = queuePosition;
    if (position != null && position > 0) return 'Queued · #$position';
    final currentStage = clean(stage);
    if (currentStage != null) return title(currentStage);
    final currentActivity = clean(activity);
    if (currentActivity != null) {
      return switch (currentActivity.toLowerCase()) {
        'queued' => 'Queued',
        'planning' => 'Planning',
        'executing' => 'Working',
        'thinking' => 'Thinking',
        'idle' => 'Done',
        _ => title(currentActivity),
      };
    }
    return switch (state) {
      'submitted' || 'accepted' => 'Queued',
      'working' || 'execute' => 'Working',
      'input-required' => 'Needs input',
      'completed' || 'plan' => 'Done',
      'failed' => 'Failed',
      'canceled' || 'deleted' => 'Canceled',
      _ => 'Working: $state',
    };
  }

  bool get failed => state == 'failed' || state == 'canceled';
  bool get needsInput => state == 'input-required';
}

class AutumnOutput {
  final List<AutumnRow> rows;
  final String? kind;
  final AutumnSchema? schema;

  const AutumnOutput(this.rows, {this.kind, this.schema});
}

class AutumnUpload {
  final String filename;
  final int? rows;
  final List<String> fields;

  const AutumnUpload({
    required this.filename,
    this.rows,
    this.fields = const <String>[],
  });

  factory AutumnUpload.fromJson(Map<String, dynamic> json) {
    final rawFields = json['fields'];
    return AutumnUpload(
      filename: (json['filename'] ?? '').toString(),
      rows: (json['rows'] as num?)?.toInt(),
      fields: rawFields is List
          ? rawFields.map((value) => value.toString()).toList()
          : const <String>[],
    );
  }
}

class AutumnCredits {
  final String? plan;
  final bool unlimited;
  final int? creditsRemaining;
  final int? creditsUsed;
  final int? creditsTotal;
  final int? monthlyCredits;
  final DateTime? billingResetAt;
  final String userId;
  final String? email;

  const AutumnCredits({
    this.plan,
    required this.unlimited,
    this.creditsRemaining,
    this.creditsUsed,
    this.creditsTotal,
    this.monthlyCredits,
    this.billingResetAt,
    required this.userId,
    this.email,
  });

  factory AutumnCredits.fromJson(Map<String, dynamic> json) {
    int? asInt(Object? value) {
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value);
      return null;
    }

    final resetRaw = json['billing_reset_at'];
    return AutumnCredits(
      plan: json['plan']?.toString(),
      unlimited: json['unlimited'] == true,
      creditsRemaining: asInt(json['credits_remaining']),
      creditsUsed: asInt(json['credits_used']),
      creditsTotal: asInt(json['credits_total']),
      monthlyCredits: asInt(json['monthly_credits']),
      billingResetAt:
          resetRaw == null ? null : DateTime.tryParse(resetRaw.toString()),
      userId: (json['user_id'] ?? '').toString(),
      email: json['email']?.toString(),
    );
  }

  bool get hasUsage =>
      creditsUsed != null ||
      creditsTotal != null ||
      creditsRemaining != null ||
      monthlyCredits != null;

  int? get resolvedTotal {
    if (creditsTotal != null) return creditsTotal;
    final remaining = creditsRemaining;
    final used = creditsUsed;
    if (remaining != null && used != null) return remaining + used;
    return monthlyCredits;
  }

  int? get resolvedRemaining {
    if (creditsRemaining != null) return creditsRemaining;
    final total = resolvedTotal;
    final used = creditsUsed;
    if (total != null && used != null) {
      final value = total - used;
      return value < 0 ? 0 : value;
    }
    return null;
  }

  double? get remainingFraction {
    if (unlimited) return 1.0;
    final total = resolvedTotal;
    final remaining = resolvedRemaining;
    if (total == null || total <= 0 || remaining == null) return null;
    if (remaining <= 0) return 0.0;
    if (remaining >= total) return 1.0;
    return remaining / total;
  }
}
