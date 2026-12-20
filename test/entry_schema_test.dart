import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/services/autumn/autumn_models.dart';
import 'package:autumn_g2/services/autumn/autumn_schema.dart';
import 'package:autumn_g2/services/autumn/company_schema.dart';
import 'package:autumn_g2/services/autumn/entry_scaffold.dart';

void main() {
  test('schema metadata orders row fields and picks a name field', () {
    final schema = AutumnSchema.fromJson(
      <String, dynamic>{
        'person_name': <String, dynamic>{
          'type': 'name',
          'priority': true,
        },
        'institution': <String, dynamic>{'type': 'str'},
        'profile_url': <String, dynamic>{'type': 'url'},
      },
      <String>['person_name', 'institution', 'profile_url'],
    );
    final row = AutumnRow.fromJson(<String, dynamic>{
      'profile_url': <String, dynamic>{'value': 'https://example.com/a'},
      'rule_match': <String, dynamic>{'value': 'match'},
      'institution': <String, dynamic>{'value': 'Northwind Computing Center'},
      'person_name': <String, dynamic>{'value': 'Ada Lovelace'},
    });

    expect(schema.order, <String>['person_name', 'institution', 'profile_url']);
    expect(schema.titleKey(row.fields.keys), 'person_name');
    expect(
      schema.orderedKeys(row.fields.keys),
      <String>['person_name', 'institution', 'profile_url', 'rule_match'],
    );

    final scaffold = AutumnEntryScaffold.fromRow(row, schema: schema);
    expect(scaffold.title, 'Ada Lovelace');
    expect(scaffold.imageUrl, isNull);
    expect(scaffold.fields.map((field) => field.key), <String>[
      'institution',
      'profile_url',
      'rule_match',
    ]);
    expect(
      scaffold.fields.map((field) => field.label),
      <String>['Institution', 'Profile url', 'Match'],
    );
    expect(scaffold.fields.last.isRule, isTrue);
    expect(scaffold.fields.last.isRuleMatch, isTrue);
    expect(scaffold.fields.last.isRuleNotMatch, isFalse);
    expect(autumnFieldLabel('rule_studies_graph_theory'), 'Studies graph theory');
    expect(autumnFieldLabel('region_since'), 'Region since');
    expect(isRuleMatchValue('match'), isTrue);
    expect(isRuleMatchValue('matched'), isFalse);
    expect(isRuleNotMatchValue('not match'), isTrue);
    expect(isRuleNotMatchValue('no_match'), isTrue);
    expect(isRuleNotMatchValue('unclear'), isFalse);
    expect(isRuleNotMatchValue('unsure'), isFalse);
    expect(isRuleUnclearValue('unclear'), isTrue);
    expect(isRuleUnclearValue('unsure'), isTrue);
    expect(isRuleUnclearValue('unknown'), isTrue);
    expect(isRuleUnclearValue('match'), isFalse);
    expect(isRuleUnclearValue('not match'), isFalse);
  });

  test('scaffold exposes title, image, summary and explicit remaining fields', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Acme AI'},
      'logo': <String, dynamic>{'value': '/dev/logo.png'},
      'summary': <String, dynamic>{'value': 'Inference infrastructure'},
      'website': <String, dynamic>{'value': 'https://acme.ai'},
    });

    final scaffold = AutumnEntryScaffold.fromRow(row);
    expect(scaffold.title, 'Acme AI');
    expect(scaffold.imageUrl, '/dev/logo.png');
    expect(scaffold.summary?.key, 'summary');
    expect(scaffold.summary?.value, 'Inference infrastructure');
    expect(scaffold.fields.map((field) => field.key), <String>[
      'summary',
      'website',
    ]);
  });

  test('company fallback uses scaffold when no full schema is known', () {
    final schema = AutumnSchema.fromJson(
      <String, dynamic>{
        'name': <String, dynamic>{'type': 'name'},
        'institution': <String, dynamic>{'type': 'str'},
      },
      <String>['name', 'institution'],
    );
    final row = AutumnRow.fromJson(<String, dynamic>{
      'rule_match': <String, dynamic>{'value': 'match'},
      'institution': <String, dynamic>{'value': 'Harborlight Institute of Technology'},
      'name': <String, dynamic>{'value': 'Avery Chen'},
    });

    final company = AutumnCompanySchema.parse(row, schema: schema);
    expect(company.name, 'Avery Chen');
    expect(company.logoUrl, isNull);
    expect(company.subtitle, 'Institution: Harborlight Institute of Technology');
    expect(company.subtitleKey, 'institution');
    expect(
      company.description,
      'Institution: Harborlight Institute of Technology',
    );
  });
}
