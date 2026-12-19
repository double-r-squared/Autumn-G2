import '../services/autumn/autumn_models.dart';
import '../services/autumn/autumn_schema.dart';

class SavedTask {
  String id;
  String title;
  bool titleCustomized;
  bool hasPrompted;
  bool isDraft;
  List<String> prompts;
  List<AutumnRow> rows;
  String? outputKind;
  String? error;
  String? lastMessage;
  String? answer;
  int? toolCalls;
  List<String> toolNames;
  List<String> responses;
  List<AutumnActivityGroup> activityGroups;
  int? creditsUsed;
  int? elapsedSeconds;
  int? remoteRowCount;
  AutumnSchema? schema;
  final DateTime createdAt;
  DateTime updatedAt;

  SavedTask({
    required this.id,
    required this.title,
    this.titleCustomized = false,
    this.hasPrompted = false,
    this.isDraft = false,
    List<String>? prompts,
    List<AutumnRow>? rows,
    this.outputKind,
    this.error,
    this.lastMessage,
    this.answer,
    this.toolCalls,
    List<String>? toolNames,
    List<String>? responses,
    List<AutumnActivityGroup>? activityGroups,
    this.creditsUsed,
    this.elapsedSeconds,
    this.remoteRowCount,
    this.schema,
    required this.createdAt,
    DateTime? updatedAt,
  })  : prompts = prompts ?? <String>[],
        rows = rows ?? <AutumnRow>[],
        toolNames = toolNames ?? <String>[],
        responses = responses ?? <String>[],
        activityGroups = activityGroups ?? <AutumnActivityGroup>[],
        updatedAt = updatedAt ?? createdAt;

  int get resultCount => rows.isNotEmpty ? rows.length : (remoteRowCount ?? 0);

  factory SavedTask.fromJson(Map<String, dynamic> json) {
    final rawRows = json['rows'];
    final rows = rawRows is List
        ? rawRows
            .whereType<Map>()
            .map((row) => AutumnRow.fromJson(row.cast<String, dynamic>()))
            .toList()
        : <AutumnRow>[];
    final rawPrompts = json['prompts'];
    final prompts = rawPrompts is List
        ? rawPrompts.map((value) => value.toString()).toList()
        : <String>[];
    final rawToolNames = json['tool_names'];
    final toolNames = rawToolNames is List
        ? rawToolNames.map((value) => value.toString()).toList()
        : <String>[];
    final rawResponses = json['responses'];
    final responses = rawResponses is List
        ? rawResponses.map((value) => value.toString()).toList()
        : <String>[];
    final rawActivityGroups = json['activity_groups'];
    final activityGroups = rawActivityGroups is List
        ? rawActivityGroups
            .whereType<Map>()
            .map(
              (group) => AutumnActivityGroup.fromJson(
                group.cast<String, dynamic>(),
              ),
            )
            .toList()
        : <AutumnActivityGroup>[];
    final storedSchema = AutumnSchema.fromStored(json['output_schema']);
    final created = DateTime.tryParse(json['created_at']?.toString() ?? '') ??
        DateTime.now();
    final updated = DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
        created;
    return SavedTask(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Untitled task').toString(),
      titleCustomized: json['title_customized'] == true,
      hasPrompted: json['has_prompted'] == true || prompts.isNotEmpty,
      isDraft: json['is_draft'] == true,
      prompts: prompts,
      rows: rows,
      outputKind: json['output_kind']?.toString(),
      error: json['error']?.toString(),
      lastMessage: json['last_message']?.toString(),
      answer: json['answer']?.toString(),
      toolCalls: (json['tool_calls'] as num?)?.toInt(),
      toolNames: toolNames,
      responses: responses,
      activityGroups: activityGroups,
      creditsUsed: (json['credits_used'] as num?)?.toInt(),
      elapsedSeconds: (json['elapsed_seconds'] as num?)?.toInt(),
      remoteRowCount: (json['remote_row_count'] as num?)?.toInt(),
      schema: storedSchema.isEmpty ? null : storedSchema,
      createdAt: created,
      updatedAt: updated,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'title_customized': titleCustomized,
      'has_prompted': hasPrompted,
      'is_draft': isDraft,
      'prompts': prompts,
      'rows': rows.map((row) => row.toJson()).toList(),
      'output_kind': outputKind,
      'error': error,
      'last_message': lastMessage,
      'answer': answer,
      'tool_calls': toolCalls,
      'tool_names': toolNames,
      'responses': responses,
      'activity_groups': activityGroups.map((group) => group.toJson()).toList(),
      'credits_used': creditsUsed,
      'elapsed_seconds': elapsedSeconds,
      'remote_row_count': remoteRowCount,
      'output_schema': schema?.toJson(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
