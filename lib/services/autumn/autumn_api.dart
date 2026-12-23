import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'autumn_endpoint.dart';
import 'autumn_models.dart';
import 'autumn_schema.dart';

abstract class AutumnApi {
  Future<List<AutumnTask>> listTasks({int limit = 50});
  Future<AutumnTask> getTask(String taskId);
  Future<AutumnTask> start(
    String prompt, {
    String version = 'ranger',
    String? taskId,
    List<String> inputFiles = const <String>[],
  });
  Future<String> createDraft({String? name});
  Future<AutumnUpload> upload(String taskId, String filename, List<int> bytes);
  Future<AutumnTask> wait(
    String taskId, {
    void Function(AutumnTask task)? onUpdate,
  });
  Future<AutumnOutput> rows(String taskId);
  void dispose();
}

class HttpAutumnApi implements AutumnApi {
  final String apiKey;
  final http.Client _client;

  HttpAutumnApi(this.apiKey, {http.Client? client})
      : _client = client ?? http.Client();

  Map<String, String> get _headers => <String, String>{
        'X-API-Key': apiKey,
        'Content-Type': 'application/json',
      };

  @override
  Future<List<AutumnTask>> listTasks({int limit = 50}) async {
    final capped = limit.clamp(1, 200).toInt();
    final response = await _client.get(
      Uri.parse(autumnApiUrl('/task?limit=$capped')),
      headers: _headers,
    );
    final body = response.body.isEmpty ? null : jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AutumnException(_errorMessage(response, body));
    }
    if (body is! List) return const <AutumnTask>[];
    return body
        .whereType<Map>()
        .map((item) => AutumnTask.fromJson(item.cast<String, dynamic>()))
        .where((task) => task.id.isNotEmpty)
        .toList();
  }

  @override
  Future<AutumnTask> getTask(String taskId) async {
    final response = await _client.get(
      Uri.parse(autumnApiUrl('/task/$taskId?wait=0')),
      headers: _headers,
    );
    return AutumnTask.fromJson(_decode(response));
  }

  @override
  Future<AutumnTask> start(
    String prompt, {
    String version = 'ranger',
    String? taskId,
    List<String> inputFiles = const <String>[],
  }) async {
    final response = await _client.post(
      Uri.parse(autumnApiUrl('/task')),
      headers: _headers,
      body: jsonEncode(<String, dynamic>{
        'prompt': prompt,
        'clarify': false,
        'version': version,
        if (taskId != null && taskId.trim().isNotEmpty) 'task_id': taskId,
        if (inputFiles.isNotEmpty) 'input_files': inputFiles,
      }),
    );
    return AutumnTask.fromJson(_decode(response));
  }

  @override
  Future<String> createDraft({String? name}) async {
    final trimmed = name?.trim() ?? '';
    final response = await _client.post(
      Uri.parse(autumnApiUrl('/tasks/draft')),
      headers: _headers,
      body: jsonEncode(<String, dynamic>{
        if (trimmed.isNotEmpty) 'name': trimmed,
      }),
    );
    final task = AutumnTask.fromJson(_decode(response));
    if (task.id.isEmpty) {
      throw const AutumnException('Autumn API did not return a draft task id.');
    }
    return task.id;
  }

  @override
  Future<AutumnUpload> upload(
    String taskId,
    String filename,
    List<int> bytes,
  ) async {
    final uri = Uri.parse(autumnApiUrl('/upload')).replace(
      queryParameters: <String, String>{
        'task_id': taskId,
        'filename': filename,
      },
    );
    final response = await _client.post(
      uri,
      headers: <String, String>{
        'X-API-Key': apiKey,
        'Content-Type': 'application/octet-stream',
      },
      body: bytes,
    );
    final upload = AutumnUpload.fromJson(_decode(response));
    if (upload.filename.isEmpty) {
      throw const AutumnException(
        'Autumn API did not return an uploaded filename.',
      );
    }
    return upload;
  }

  @override
  Future<AutumnTask> wait(
    String taskId, {
    void Function(AutumnTask task)? onUpdate,
  }) async {
    while (true) {
      final response = await _client.get(
        Uri.parse(autumnApiUrl('/task/$taskId?wait=50')),
        headers: _headers,
      );

      if (response.statusCode == 429 || response.statusCode == 503) {
        final seconds = int.tryParse(response.headers['retry-after'] ?? '') ?? 5;
        await Future<void>.delayed(Duration(seconds: seconds));
        continue;
      }

      final task = AutumnTask.fromJson(_decode(response));
      onUpdate?.call(task);
      if (task.done) return task;
    }
  }

  @override
  Future<AutumnOutput> rows(String taskId) async {
    final response = await _client.get(
      Uri.parse(autumnApiUrl('/task/$taskId/output?limit=100')),
      headers: _headers,
    );
    final json = _decode(response);
    final rows = json['rows'];
    final output = json['output'];
    String? kind;
    AutumnSchema? schema;
    if (output is Map) {
      kind = output['kind']?.toString();
      final parsed = AutumnSchema.fromJson(
        output['schema'],
        output['schema_order'],
      );
      if (!parsed.isEmpty) schema = parsed;
    } else if (json['kind'] != null) {
      kind = json['kind'].toString();
    }
    return AutumnOutput(
      rows is! List
          ? const <AutumnRow>[]
          : rows
              .whereType<Map>()
              .map((row) => AutumnRow.fromJson(row.cast<String, dynamic>()))
              .toList(),
      kind: kind,
      schema: schema,
    );
  }

  String _errorMessage(http.Response response, Object? body) {
    final message = body is Map
        ? (body['message'] ??
            (body['error'] is Map ? body['error']['message'] : null))
        : null;
    return 'Autumn API error (${response.statusCode}): '
        '${message ?? response.body}';
  }

  Map<String, dynamic> _decode(http.Response response) {
    final body = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AutumnException(_errorMessage(response, body));
    }

    return body is Map ? body.cast<String, dynamic>() : <String, dynamic>{};
  }

  @override
  void dispose() => _client.close();
}

class FixtureAutumnApi implements AutumnApi {
  final String path;
  final http.Client _client;
  Map<String, dynamic>? _fixture;

  FixtureAutumnApi({this.path = 'dev/autumn_response.json', http.Client? client})
      : _client = client ?? http.Client();

  Future<Map<String, dynamic>> _load() async {
    if (_fixture != null) return _fixture!;

    final response = await _client.get(Uri.base.resolve(path));
    if (response.statusCode != 200) {
      final fallback = path.startsWith('/') ? null : _client.get(
        Uri.base.resolve('/$path'),
      );
      if (fallback == null) {
        throw AutumnException(
          'Canned response not found at /$path. '
          'Create it locally; the file is gitignored.',
        );
      }
      final retry = await fallback;
      if (retry.statusCode != 200) {
        throw AutumnException(
          'Canned response not found at /$path. '
          'Create it locally; the file is gitignored.',
        );
      }
      return _parseFixture(retry.body);
    }

    return _parseFixture(response.body);
  }

  Map<String, dynamic> _parseFixture(String body) {
    final json = jsonDecode(body);
    if (json is! Map) {
      throw const AutumnException('Canned response must be a JSON object.');
    }
    return _fixture = json.cast<String, dynamic>();
  }

  Map<String, dynamic> _taskJson(Map<String, dynamic> fixture) {
    final task = fixture['task'];
    if (task is Map) return task.cast<String, dynamic>();
    return <String, dynamic>{
      'task_id': 'fixture-task',
      'state': 'completed',
      'done': true,
    };
  }

  @override
  Future<List<AutumnTask>> listTasks({int limit = 50}) async =>
      const <AutumnTask>[];

  @override
  Future<AutumnTask> getTask(String taskId) => completedTask();

  @override
  Future<AutumnTask> start(
    String prompt, {
    String version = 'ranger',
    String? taskId,
    List<String> inputFiles = const <String>[],
  }) async {
    final fixture = await _load();
    final task = Map<String, dynamic>.from(_taskJson(fixture));
    task['done'] = false;
    task['state'] = 'working';
    return AutumnTask.fromJson(task);
  }

  @override
  Future<String> createDraft({String? name}) async => 'fixture-draft';

  @override
  Future<AutumnUpload> upload(
    String taskId,
    String filename,
    List<int> bytes,
  ) async {
    throw const AutumnException(
      'File uploads need the live API. Turn off "Use canned response" in Settings.',
    );
  }

  @override
  Future<AutumnTask> wait(
    String taskId, {
    void Function(AutumnTask task)? onUpdate,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final fixture = await _load();
    final task = AutumnTask.fromJson(_taskJson(fixture));
    onUpdate?.call(task);
    return task;
  }

  Future<AutumnTask> completedTask() async {
    final fixture = await _load();
    return AutumnTask.fromJson(_taskJson(fixture));
  }

  @override
  Future<AutumnOutput> rows(String taskId) async {
    final fixture = await _load();
    final output = fixture['output'];
    final rows = output is Map ? output['rows'] : null;
    final kind = output is Map ? output['kind']?.toString() : null;
    AutumnSchema? schema;
    if (output is Map) {
      final parsed = AutumnSchema.fromJson(
        output['schema'],
        output['schema_order'],
      );
      if (!parsed.isEmpty) schema = parsed;
    }
    return AutumnOutput(
      rows is! List
          ? const <AutumnRow>[]
          : rows
              .whereType<Map>()
              .map((row) => AutumnRow.fromJson(row.cast<String, dynamic>()))
              .toList(),
      kind: kind,
      schema: schema,
    );
  }

  void reload() => _fixture = null;

  @override
  void dispose() => _client.close();
}
