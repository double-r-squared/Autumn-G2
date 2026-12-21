import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:autumn_g2/services/autumn/autumn_api.dart';

void main() {
  test('HttpAutumnApi returns rows with output kind', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode(<String, dynamic>{
          'total': 1,
          'rows': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': <String, dynamic>{'value': 'Claude Shannon'},
            },
          ],
          'output': <String, dynamic>{
            'id': 'people',
            'kind': 'person',
            'path': 'outputs/people.jsonl',
            'schema': <String, dynamic>{
              'name': <String, dynamic>{
                'type': 'name',
                'description': 'Person name',
                'priority': true,
              },
            },
            'schema_order': <String>['name'],
          },
        }),
        200,
      );
    });
    final api = HttpAutumnApi('test_key', client: client);

    final output = await api.rows('task-1');

    expect(captured.headers['X-API-Key'], 'test_key');
    expect(
      captured.url.toString(),
      'https://autumn-g2-proxy.roadview.workers.dev/task/task-1/output?limit=100',
    );
    expect(output.kind, 'person');
    expect(output.rows, hasLength(1));
    expect(output.rows.single.title, 'Claude Shannon');
    expect(output.schema?.fields['name']?.type, 'name');
    expect(output.schema?.fields['name']?.priority, isTrue);
    expect(output.schema?.order, <String>['name']);
    api.dispose();
  });

  test('HttpAutumnApi fetches a single task status without waiting', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode(<String, dynamic>{
          'task_id': 'srv1',
          'name': 'Cascadia Graph Theory Researchers',
          'state': 'completed',
          'done': true,
          'message': 'Done',
          'spec': <String, dynamic>{'brief': 'Build a sample graph theory table'},
          'credits_used': 303,
          'events': <Map<String, dynamic>>[
            <String, dynamic>{'type': 'tool_result', 'tool': 'search'},
            <String, dynamic>{'type': 'tool_result', 'tool': 'enrich'},
          ],
        }),
        200,
      );
    });
    final api = HttpAutumnApi('test_key', client: client);
    final task = await api.getTask('srv1');

    expect(
      captured.url.toString(),
      'https://autumn-g2-proxy.roadview.workers.dev/task/srv1?wait=0',
    );
    expect(task.message, 'Done');
    expect(task.prompts, <String>['Build a sample graph theory table']);
    expect(task.toolCalls, 2);
    expect(task.toolNames, <String>['search', 'enrich']);
    expect(task.creditsUsed, 303);
    api.dispose();
  });

  test('HttpAutumnApi lists remote task summaries', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'task_id': 'srv1',
            'name': 'Cascadia Graph Theory Researchers',
            'state': 'submitted',
            'done': false,
            'rows': 16,
            'created_at': '2026-11-17T13:53:23.181384+00:00',
            'updated_at': '2026-11-17T14:16:22.288656+00:00',
          },
        ]),
        200,
      );
    });
    final api = HttpAutumnApi('test_key', client: client);

    final tasks = await api.listTasks(limit: 20);

    expect(captured.headers['X-API-Key'], 'test_key');
    expect(captured.url.toString(), 'https://autumn-g2-proxy.roadview.workers.dev/task?limit=20');
    expect(tasks, hasLength(1));
    expect(tasks.single.id, 'srv1');
    expect(tasks.single.name, 'Cascadia Graph Theory Researchers');
    expect(tasks.single.state, 'submitted');
    expect(tasks.single.rowCount, 16);
    expect(tasks.single.createdAt, isNotNull);
    expect(tasks.single.updatedAt, isNotNull);
    api.dispose();
  });

  test('HttpAutumnApi sends model tier, draft task id, and input files', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode(<String, dynamic>{
          'task_id': 'task-1',
          'state': 'working',
          'done': false,
        }),
        200,
      );
    });
    final api = HttpAutumnApi('test_key', client: client);

    await api.start(
      'Enrich leads',
      version: 'scout',
      taskId: 'draft-1',
      inputFiles: const <String>['upload_1.jsonl'],
    );

    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    expect(captured.url.toString(), 'https://autumn-g2-proxy.roadview.workers.dev/task');
    expect(body['prompt'], 'Enrich leads');
    expect(body['version'], 'scout');
    expect(body['task_id'], 'draft-1');
    expect(body['input_files'], <String>['upload_1.jsonl']);
    api.dispose();
  });

  test('HttpAutumnApi creates a draft and uploads a file', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/tasks/draft') {
        return http.Response(jsonEncode(<String, dynamic>{'task_id': 'draft-1'}), 200);
      }
      if (request.url.path == '/upload') {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'filename': 'upload_1.jsonl',
            'rows': 2,
            'fields': <String>['name', 'company'],
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });
    final api = HttpAutumnApi('test_key', client: client);

    final draftId = await api.createDraft(name: 'Leads');
    expect(draftId, 'draft-1');
    expect(requests.first.method, 'POST');
    expect(requests.first.url.toString(), 'https://autumn-g2-proxy.roadview.workers.dev/tasks/draft');
    expect(requests.first.headers['X-API-Key'], 'test_key');
    expect(jsonDecode(requests.first.body)['name'], 'Leads');

    final upload = await api.upload(draftId, 'leads.csv', <int>[1, 2, 3]);
    expect(upload.filename, 'upload_1.jsonl');
    expect(upload.rows, 2);
    expect(upload.fields, <String>['name', 'company']);
    final request = requests.last;
    expect(
      request.url.toString(),
      'https://autumn-g2-proxy.roadview.workers.dev/upload?task_id=draft-1&filename=leads.csv',
    );
    expect(request.headers['X-API-Key'], 'test_key');
    expect(request.headers['Content-Type'], 'application/octet-stream');
    expect(request.bodyBytes, <int>[1, 2, 3]);
    api.dispose();
  });

  test('HttpAutumnApi waits with progress callbacks', () async {
    var calls = 0;
    final updates = <String>[];
    final client = MockClient((request) async {
      calls++;
      return http.Response(
        jsonEncode(<String, dynamic>{
          'task_id': 'task-1',
          'state': calls == 1 ? 'working' : 'completed',
          'done': calls > 1,
          'message': calls == 1 ? 'Working' : 'Done',
          'progress': <String, dynamic>{'rows': calls},
        }),
        200,
      );
    });
    final api = HttpAutumnApi('test_key', client: client);
    final task = await api.wait(
      'task-1',
      onUpdate: (update) => updates.add('${update.state}:${update.rowCount}'),
    );
    expect(task.done, isTrue);
    expect(updates, <String>['working:1', 'completed:2']);
    api.dispose();
  });
}
