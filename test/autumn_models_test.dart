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

  test('task reads status, progress, response text, and terminal states', () {
    final task = AutumnTask.fromJson(<String, dynamic>{
      'task_id': 'abc',
      'state': 'failed',
      'done': true,
      'message': 'Working on it',
      'answer': 'Final answer',
      'progress': <String, dynamic>{'rows': 4, 'target': 10},
      'tool_calls': 3,
      'credits_used': 7,
    });

    expect(task.id, 'abc');
    expect(task.rowCount, 4);
    expect(task.progressTarget, 10);
    expect(task.message, 'Working on it');
    expect(task.answer, 'Final answer');
    expect(task.toolCalls, 3);
    expect(task.creditsUsed, 7);
    expect(task.failed, isTrue);
    expect(task.needsInput, isFalse);

    final queued = AutumnTask.fromJson(<String, dynamic>{
      'task_id': 'queued',
      'state': 'submitted',
      'done': false,
      'stage': 'searching_web',
      'queue': <String, dynamic>{'position': 2, 'eta_s': 12},
    });
    expect(queued.queuePosition, 2);
    expect(queued.statusLabel, 'Queued · #2');

    final eventsTask = AutumnTask.fromJson(<String, dynamic>{
      'task_id': 'ev',
      'state': 'working',
      'done': false,
      'events': <Map<String, dynamic>>[
        <String, dynamic>{'type': 'tool_start'},
        <String, dynamic>{'type': 'text_delta'},
        <String, dynamic>{'type': 'tool_result'},
      ],
    });
    expect(eventsTask.toolCalls, 2);
    expect(eventsTask.statusLabel, 'Working');

    final staged = AutumnTask.fromJson(<String, dynamic>{
      'task_id': 'stage',
      'state': 'working',
      'done': false,
      'stage': 'collecting_sources',
      'output_count': 5,
    });
    expect(staged.statusLabel, 'Collecting sources');
    expect(staged.rowCount, 5);

    final legacy = AutumnTask.fromJson(<String, dynamic>{
      'task_id': 'legacy',
      'status': 'accepted',
      'activity': 'planning',
      'done': false,
    });
    expect(legacy.statusLabel, 'Planning');

    final summary = AutumnTask.fromJson(<String, dynamic>{
      'task_id': 'sum',
      'name': 'Server task',
      'state': 'submitted',
      'done': false,
      'rows': 16,
      'created_at': '2026-11-17T13:53:23.181384+00:00',
      'updated_at': '2026-11-17T14:16:22.288656+00:00',
    });
    expect(summary.name, 'Server task');
    expect(summary.rowCount, 16);
    expect(summary.createdAt, isNotNull);
    expect(summary.updatedAt, isNotNull);

    final detailed = AutumnTask.fromJson(<String, dynamic>{
      'task_id': 'srv1',
      'state': 'completed',
      'done': true,
      'message': 'Later final reply',
      'spec': <String, dynamic>{'brief': 'Build a sample graph theory table'},
      'queued_messages': <Map<String, dynamic>>[
        <String, dynamic>{'text': 'Make it 50', 'state': 'sent'},
        <String, dynamic>{'text': 'Dropped ask', 'state': 'dropped'},
      ],
      'events': <Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'message',
          'text': 'Earlier reply',
          'run_id': 'run-1',
        },
        <String, dynamic>{
          'type': 'tool_result',
          'tool': 'search',
          'duration_ms': 5900,
          'count': 2,
          'code_event_id': 'evt-1',
        },
        <String, dynamic>{
          'type': 'execute_tool_called',
          'tool': 'enrich',
          'code_event_id': 'evt-1',
        },
      ],
      'credits_used': 303,
      'elapsed_s': 488,
    });
    expect(detailed.prompts, <String>[
      'Build a sample graph theory table',
      'Make it 50',
    ]);
    expect(detailed.responses, <String>['Earlier reply', 'Later final reply']);
    expect(detailed.toolCalls, 2);
    expect(detailed.toolNames, <String>['search', 'enrich']);
    expect(detailed.activityGroups, hasLength(1));
    expect(detailed.activityGroups.single.summary, 'Ran commands, used tools');
    expect(detailed.activityGroups.single.entries, hasLength(1));
    expect(detailed.activityGroups.single.entries.single.kind, 'command');
    expect(detailed.activityGroups.single.entries.single.text, 'Ran enrich');
    expect(detailed.creditsUsed, 303);
    expect(detailed.elapsedSeconds, 488);
  });
}
