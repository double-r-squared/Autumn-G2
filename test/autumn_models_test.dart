import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/services/autumn/autumn_models.dart';

void main() {
  test('row parses cells, skips metadata, and keeps sources', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs', 'source_id': 's1'},
      'tags': <String, dynamic>{
        'value': <String>['gpu', 'serverless'],
        'source_id': 's1',
      },
      '_row_id': 'row-1',
      '_sources': <String, dynamic>{'s1': 'https://modal.com'},
    });

    expect(row.title, 'Modal Labs');
    expect(row.columns, hasLength(2));
    expect(row.columns.last.value.value, 'gpu, serverless');
    expect(row.sources['s1'], 'https://modal.com');
  });

  test('title falls back to the first non-empty field', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'description': <String, dynamic>{'value': 'First value'},
    });
    expect(row.title, 'First value');
  });

  test('task reads status, progress, and terminal states', () {
    final task = AutumnTask.fromJson(<String, dynamic>{
      'task_id': 'abc',
      'state': 'failed',
      'done': true,
      'progress': <String, dynamic>{'rows': 4},
    });

    expect(task.id, 'abc');
    expect(task.rowCount, 4);
    expect(task.failed, isTrue);
    expect(task.needsInput, isFalse);
  });
}
