import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/models/autumn_case.dart';
import 'package:autumn_g2/services/autumn/autumn_models.dart';

void main() {
  test('case round-trips rows, lists, prompts and title flags', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Claude Shannon'},
      'experience': <String, dynamic>{
        'value': <String>['Bell Labs', 'MIT'],
      },
      '_sources': <String, dynamic>{'s1': 'https://example.com'},
    });
    final item = AutumnCase(
      id: 'case-1',
      title: 'My case',
      titleCustomized: true,
      hasPrompted: true,
      prompts: <String>['Find people'],
      rows: <AutumnRow>[row],
      outputKind: 'person',
      createdAt: DateTime.utc(2026, 12, 17),
      updatedAt: DateTime.utc(2026, 12, 18),
    );

    final encoded = jsonEncode(item.toJson());
    final decoded = AutumnCase.fromJson(
      (jsonDecode(encoded) as Map).cast<String, dynamic>(),
    );

    expect(decoded.id, 'case-1');
    expect(decoded.title, 'My case');
    expect(decoded.titleCustomized, isTrue);
    expect(decoded.hasPrompted, isTrue);
    expect(decoded.prompts, <String>['Find people']);
    expect(decoded.outputKind, 'person');
    expect(decoded.createdAt, DateTime.utc(2026, 12, 17));
    expect(decoded.updatedAt, DateTime.utc(2026, 12, 18));
    expect(decoded.rows, hasLength(1));
    expect(decoded.rows.single.title, 'Claude Shannon');
    expect(decoded.rows.single.sources['s1'], 'https://example.com');
    final experience = decoded.rows.single.fields['experience']!;
    expect(experience.rawValue, <String>['Bell Labs', 'MIT']);
  });

  test('case defaults handle missing metadata', () {
    final item = AutumnCase(
      id: 'case-2',
      title: 'case-2 (2026-12-17)',
      createdAt: DateTime.utc(2026, 12, 17),
    );

    final decoded = AutumnCase.fromJson(item.toJson());
    expect(decoded.prompts, isEmpty);
    expect(decoded.rows, isEmpty);
    expect(decoded.titleCustomized, isFalse);
    expect(decoded.hasPrompted, isFalse);
    expect(decoded.error, isNull);
  });
}
