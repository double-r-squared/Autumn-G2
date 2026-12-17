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

class AutumnOutput {
  final List<AutumnRow> rows;
  final String? kind;

  const AutumnOutput(this.rows, {this.kind});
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
}
