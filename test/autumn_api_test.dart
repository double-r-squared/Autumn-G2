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
      'https://api.autumn.ai/task/task-1/output?limit=100',
    );
    expect(output.kind, 'person');
    expect(output.rows, hasLength(1));
    expect(output.rows.single.title, 'Claude Shannon');
    api.dispose();
  });
}
