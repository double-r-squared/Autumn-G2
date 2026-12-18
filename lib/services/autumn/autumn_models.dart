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

class AutumnActivityEntry {
  final String kind;
  final String text;
  final String details;

  const AutumnActivityEntry({
    required this.kind,
    required this.text,
    this.details = '',
  });

  factory AutumnActivityEntry.fromJson(Map<String, dynamic> json) {
    return AutumnActivityEntry(
      kind: (json['kind'] ?? json['type'] ?? '').toString(),
      text: (json['text'] ?? json['summary'] ?? '').toString(),
      details: (json['details'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'kind': kind,
      'text': text,
      'details': details,
    };
  }
}

class AutumnActivityGroup {
  final String id;
  final String summary;
  final List<AutumnActivityEntry> entries;

  const AutumnActivityGroup({
    required this.id,
    required this.summary,
    required this.entries,
  });

  factory AutumnActivityGroup.fromJson(Map<String, dynamic> json) {
    final raw = json['entries'];
    return AutumnActivityGroup(
      id: (json['id'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      entries: raw is List
          ? raw
              .whereType<Map>()
              .map(
                (entry) => AutumnActivityEntry.fromJson(
                  entry.cast<String, dynamic>(),
                ),
              )
              .toList()
          : const <AutumnActivityEntry>[],
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'summary': summary,
      'entries': entries.map((entry) => entry.toJson()).toList(),
    };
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
  final List<String> responses;
  final List<String> toolNames;
  final List<AutumnActivityGroup> activityGroups;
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
    this.responses = const <String>[],
    this.toolNames = const <String>[],
    this.activityGroups = const <AutumnActivityGroup>[],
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
    final activityGroups = <AutumnActivityGroup>[];
    final responseTexts = <String>[];
    void addResponse(String? raw) {
      final text = raw?.trim();
      if (text == null || text.isEmpty) return;
      if (responseTexts.any((existing) => existing == text)) return;
      responseTexts.add(text);
    }

    bool isToolEvent(String type, String? tool) {
      if (tool != null && tool.trim().isNotEmpty) return true;
      return type.contains('tool');
    }

    String oneLineText(String value) =>
        value.replaceAll(RegExp(r'\s+'), ' ').trim();

    String shorten(String value, int max) =>
        value.length <= max ? value : '${value.substring(0, max)}...';

    Map<String, dynamic> compactEvent(Map<String, dynamic> event) {
      return <String, dynamic>{
        for (final entry in event.entries)
          if (entry.key != 'seq' && entry.key != 'id') entry.key: entry.value,
      };
    }

    String prettyJson(Object? value) {
      try {
        return shorten(const JsonEncoder.withIndent('  ').convert(value), 1800);
      } catch (_) {
        return shorten(value.toString(), 1800);
      }
    }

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
          final type = (event['type'] ?? event['kind'] ?? event['event'] ?? '')
              .toString()
              .toLowerCase();
          final tool = event['tool']?.toString().trim();
          if (!isToolEvent(type, tool)) continue;
          if (!type.contains('tool')) continue;
          count++;
        }
        return count;
      }
      return null;
    }

    final events = json['events'];
    if (events is List) {
      final rawGroups = <List<Map<String, dynamic>>>[];
      var currentGroup = <Map<String, dynamic>>[];
      for (final raw in events) {
        if (raw is! Map) continue;
        final event = raw.cast<String, dynamic>();
        final lowerType =
            (event['type'] ?? event['kind'] ?? event['event'] ?? '')
                .toString()
                .toLowerCase();
        if (lowerType == 'message') {
          addResponse(
            (event['message'] ?? event['text'] ?? event['content'])?.toString(),
          );
        }
        if (lowerType == 'execute_turn_context' && currentGroup.isNotEmpty) {
          rawGroups.add(currentGroup);
          currentGroup = <Map<String, dynamic>>[];
        }
        currentGroup.add(event);
      }
      if (currentGroup.isNotEmpty) rawGroups.add(currentGroup);

      for (var gi = 0; gi < rawGroups.length; gi++) {
        final groupEvents = rawGroups[gi];
        final entries = <AutumnActivityEntry>[];
        final categories = <String>{};
        final toolEvents = <String, List<Map<String, dynamic>>>{};
        final thoughtParts = <String>[];
        String? turnId;

        void flushThought() {
          if (thoughtParts.isEmpty) return;
          final text = thoughtParts.join(' ').trim();
          thoughtParts.clear();
          if (text.isEmpty) return;
          entries.add(
            AutumnActivityEntry(
              kind: 'thought',
              text: oneLineText(text),
              details: text,
            ),
          );
        }

        for (final event in groupEvents) {
          final type =
              (event['type'] ?? event['kind'] ?? event['event'] ?? '')
                  .toString();
          final lowerType = type.toLowerCase();
          final tool = event['tool']?.toString().trim();
          switch (lowerType) {
            case 'execute_turn_context':
              final turn = event['turn'] ?? event['turn_number'];
              if (turn != null) turnId = turn.toString();
              break;
            case 'thinking_delta':
              categories.add('thought');
              final text = event['text']?.toString();
              if (text != null && text.trim().isNotEmpty) {
                thoughtParts.add(text.trim());
              }
              break;
            case 'execute_tool_called':
              flushThought();
              categories.add('command');
              final toolName =
                  (tool != null && tool.isNotEmpty) ? tool : 'command';
              final args = event['arguments'];
              String text;
              String details;
              if (args is Map) {
                final code = args['code']?.toString();
                if (code != null && code.trim().isNotEmpty) {
                  text = 'Ran ${oneLineText(code)}';
                  details = prettyJson(args);
                } else if (toolName == 'finish') {
                  final status = args['status']?.toString() ?? 'done';
                  text = 'Ran finish($status)';
                  details = prettyJson(args);
                } else {
                  text =
                      'Ran $toolName(${shorten(oneLineText(args.toString()), 72)})';
                  details = prettyJson(args);
                }
              } else {
                text = 'Ran $toolName';
                details = prettyJson(compactEvent(event));
              }
              entries.add(
                AutumnActivityEntry(
                  kind: 'command',
                  text: text,
                  details: details,
                ),
              );
              if (toolName.isNotEmpty && !toolNames.contains(toolName)) {
                toolNames.add(toolName);
              }
              break;
            case 'rows_saved':
              flushThought();
              categories.add('file');
              final display = event['display'];
              var title = 'Saved rows';
              if (display is Map) {
                final displayTitle = display['title']?.toString().trim();
                if (displayTitle != null && displayTitle.isNotEmpty) {
                  title = displayTitle;
                }
              }
              final preview = event['file_preview'];
              var suffix = '';
              if (preview is Map) {
                final rows = asInt(preview['rows']);
                final columns = asInt(preview['columns']);
                if (rows != null && columns != null) {
                  suffix = ' · $rows rows, $columns columns';
                } else if (rows != null) {
                  suffix = ' · $rows rows';
                }
              }
              entries.add(
                AutumnActivityEntry(
                  kind: 'file',
                  text: '$title$suffix',
                  details: prettyJson(compactEvent(event)),
                ),
              );
              break;
            case 'phase_changed':
              flushThought();
              categories.add('plan');
              final reason = event['reason']?.toString().trim();
              entries.add(
                AutumnActivityEntry(
                  kind: 'plan',
                  text: 'Updated plan',
                  details: reason ?? prettyJson(compactEvent(event)),
                ),
              );
              break;
            default:
              if (isToolEvent(lowerType, tool)) {
                categories.add('tool');
                final name =
                    (tool != null && tool.isNotEmpty) ? tool : type;
                toolEvents.putIfAbsent(name, () => []).add(event);
                if (!toolNames.contains(name)) toolNames.add(name);
              }
          }
        }
        flushThought();

        if (entries.isEmpty && toolEvents.isNotEmpty) {
          for (final entry in toolEvents.entries) {
            final evs = entry.value;
            var resultCount = 0;
            var hasCount = false;
            num maxDuration = 0;
            int? settled;
            int? total;
            for (final event in evs) {
              final count = asInt(event['count']);
              if (count != null) {
                resultCount += count;
                hasCount = true;
              }
              final settledValue = asInt(event['settled']);
              final totalValue = asInt(event['total']);
              if (settledValue != null && totalValue != null) {
                settled = settledValue;
                total = totalValue;
              }
              final duration = event['duration_ms'];
              if (duration is num && duration > maxDuration) {
                maxDuration = duration;
              }
            }
            final parts = <String>[];
            if (hasCount && resultCount > 0) {
              parts.add('$resultCount results');
            }
            if (total != null && settled != null) {
              parts.add('$settled/$total settled');
            }
            if (maxDuration > 0) {
              if (maxDuration >= 1000) {
                parts.add('${(maxDuration / 1000).toStringAsFixed(1)}s');
              } else {
                parts.add('${maxDuration.round()}ms');
              }
            }
            if (parts.isEmpty) parts.add('${evs.length} events');
            entries.add(
              AutumnActivityEntry(
                kind: 'tool',
                text: 'Used ${entry.key} · ${parts.join(' · ')}',
                details: evs.map((e) => prettyJson(compactEvent(e))).join('\n\n'),
              ),
            );
          }
        }

        if (entries.isEmpty && categories.isEmpty) continue;
        const labels = <String, String>{
          'thought': 'thought',
          'command': 'ran commands',
          'tool': 'used tools',
          'file': 'updated files',
          'plan': 'updated plan',
        };
        const order = <String>['thought', 'command', 'tool', 'file', 'plan'];
        final summaryParts = <String>[];
        for (final category in order) {
          if (!categories.contains(category)) continue;
          var label = labels[category]!;
          if (summaryParts.isEmpty) {
            label = '${label[0].toUpperCase()}${label.substring(1)}';
          }
          summaryParts.add(label);
        }
        final summary =
            summaryParts.isEmpty ? 'Activity' : summaryParts.join(', ');
        activityGroups.add(
          AutumnActivityGroup(
            id: turnId != null ? 'turn-$turnId' : 'activity-${gi + 1}',
            summary: summary,
            entries: entries,
          ),
        );
      }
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

    final answerText = json['answer']?.toString();
    final messageText = json['message']?.toString();
    final finalResponse = (answerText != null && answerText.trim().isNotEmpty)
        ? answerText
        : messageText;
    addResponse(finalResponse);
    if (responseTexts.isEmpty && events is List) {
      String? fallbackDetail;
      for (final raw in events) {
        if (raw is! Map) continue;
        final event = raw.cast<String, dynamic>();
        final type = (event['type'] ?? '').toString().toLowerCase();
        if (type == 'phase_changed') {
          final text = event['reason']?.toString().trim();
          if (text != null && text.isNotEmpty) {
            addResponse(text);
            break;
          }
        } else if (type == 'run_finished' && fallbackDetail == null) {
          final text = event['detail']?.toString().trim();
          if (text != null && text.isNotEmpty) fallbackDetail = text;
        }
      }
      if (responseTexts.isEmpty && fallbackDetail != null) {
        addResponse(fallbackDetail);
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
      responses: responseTexts,
      toolNames: toolNames,
      activityGroups: activityGroups,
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
