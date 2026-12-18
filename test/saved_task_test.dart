import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/models/saved_task.dart';
import 'package:autumn_g2/services/autumn/autumn_models.dart';
import 'package:autumn_g2/services/autumn/autumn_schema.dart';

void main() {
  test('task round-trips rows, lists, prompts and title flags', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Claude Shannon'},
      'experience': <String, dynamic>{
        'value': <String>['Bell Labs', 'MIT'],
      },
      '_sources': <String, dynamic>{'s1': 'https://example.com'},
    });
    final item = SavedTask(
      id: 'task-1',
      title: 'My task',
      titleCustomized: true,
      hasPrompted: true,
      prompts: <String>['Find people'],
      rows: <AutumnRow>[row],
      outputKind: 'person',
      lastMessage: 'Found 3 profiles',
      answer: 'Full answer text',
      toolCalls: 3,
      toolNames: const <String>['search', 'enrich'],
      responses: const <String>['First reply', 'Second reply'],
      activityGroups: const <AutumnActivityGroup>[
        AutumnActivityGroup(
          id: 'turn-1',
          summary: 'Updated files',
          entries: <AutumnActivityEntry>[
            AutumnActivityEntry(kind: 'file', text: 'Saved 1 row'),
          ],
        ),
      ],
      creditsUsed: 7,
      elapsedSeconds: 12,
      remoteRowCount: 12,
      schema: AutumnSchema.fromJson(
        <String, dynamic>{
          'name': <String, dynamic>{'type': 'name'},
        },
        <String>['name'],
      ),
      createdAt: DateTime.utc(2026, 12, 17),
      updatedAt: DateTime.utc(2026, 12, 18),
    );

    final encoded = jsonEncode(item.toJson());
    final decoded = SavedTask.fromJson(
      (jsonDecode(encoded) as Map).cast<String, dynamic>(),
    );

    expect(decoded.id, 'task-1');
    expect(decoded.title, 'My task');
    expect(decoded.titleCustomized, isTrue);
    expect(decoded.hasPrompted, isTrue);
    expect(decoded.prompts, <String>['Find people']);
    expect(decoded.outputKind, 'person');
    expect(decoded.lastMessage, 'Found 3 profiles');
    expect(decoded.answer, 'Full answer text');
    expect(decoded.toolCalls, 3);
    expect(decoded.toolNames, <String>['search', 'enrich']);
    expect(decoded.responses, <String>['First reply', 'Second reply']);
    expect(decoded.activityGroups.single.summary, 'Updated files');
    expect(decoded.activityGroups.single.entries.single.text, 'Saved 1 row');
    expect(decoded.creditsUsed, 7);
    expect(decoded.elapsedSeconds, 12);
    expect(decoded.remoteRowCount, 12);
    expect(decoded.schema?.fields['name']?.type, 'name');
    expect(decoded.resultCount, 1);
    expect(decoded.createdAt, DateTime.utc(2026, 12, 17));
    expect(decoded.updatedAt, DateTime.utc(2026, 12, 18));
    expect(decoded.rows, hasLength(1));
    expect(decoded.rows.single.title, 'Claude Shannon');
    expect(decoded.rows.single.sources['s1'], 'https://example.com');
    final experience = decoded.rows.single.fields['experience']!;
    expect(experience.rawValue, <String>['Bell Labs', 'MIT']);
  });

  test('task defaults handle missing metadata', () {
    final item = SavedTask(
      id: 'task-2',
      title: 'task-2 (2026-12-17)',
      createdAt: DateTime.utc(2026, 12, 17),
    );

    final decoded = SavedTask.fromJson(item.toJson());
    expect(decoded.prompts, isEmpty);
    expect(decoded.rows, isEmpty);
    expect(decoded.titleCustomized, isFalse);
    expect(decoded.hasPrompted, isFalse);
    expect(decoded.error, isNull);
  });
}
