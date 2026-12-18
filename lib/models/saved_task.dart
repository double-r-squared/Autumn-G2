import '../services/autumn/autumn_models.dart';

class SavedTask {
  String id;
  String title;
  bool titleCustomized;
  bool hasPrompted;
  List<String> prompts;
  List<AutumnRow> rows;
  String? outputKind;
  String? error;
  String? lastMessage;
  String? answer;
  int? remoteRowCount;
  final DateTime createdAt;
  DateTime updatedAt;

  SavedTask({
    required this.id,
    required this.title,
    this.titleCustomized = false,
    this.hasPrompted = false,
    List<String>? prompts,
    List<AutumnRow>? rows,
    this.outputKind,
    this.error,
    this.lastMessage,
    this.answer,
    this.remoteRowCount,
    required this.createdAt,
    DateTime? updatedAt,
  })  : prompts = prompts ?? <String>[],
        rows = rows ?? <AutumnRow>[],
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
    final created = DateTime.tryParse(json['created_at']?.toString() ?? '') ??
        DateTime.now();
    final updated = DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
        created;
    return SavedTask(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Untitled task').toString(),
      titleCustomized: json['title_customized'] == true,
      hasPrompted: json['has_prompted'] == true || prompts.isNotEmpty,
      prompts: prompts,
      rows: rows,
      outputKind: json['output_kind']?.toString(),
      error: json['error']?.toString(),
      lastMessage: json['last_message']?.toString(),
      answer: json['answer']?.toString(),
      remoteRowCount: (json['remote_row_count'] as num?)?.toInt(),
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
      'prompts': prompts,
      'rows': rows.map((row) => row.toJson()).toList(),
      'output_kind': outputKind,
      'error': error,
      'last_message': lastMessage,
      'answer': answer,
      'remote_row_count': remoteRowCount,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
