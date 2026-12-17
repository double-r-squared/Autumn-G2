import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/services/autumn/autumn_models.dart';
import 'package:autumn_g2/services/autumn/profile_schema.dart';

void main() {
  test('maps a person row schema onto the profile template', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Claude Shannon'},
      'headline': <String, dynamic>{'value': 'Father of information theory'},
      'image_url': <String, dynamic>{'value': '/dev/profile_claude_shannon.png'},
      'location': <String, dynamic>{'value': 'Cambridge, Massachusetts'},
      'about': <String, dynamic>{'value': 'Mathematician and engineer.'},
      'experience': <String, dynamic>{
        'value': <String>['Bell Labs (1941–1972)', 'MIT (1956–1978)'],
      },
      'education': <String, dynamic>{
        'value': <String>['University of Michigan', 'MIT'],
      },
      'notes': <String, dynamic>{
        'value': <String>['Published A Mathematical Theory of Communication'],
      },
      'links': <String, dynamic>{
        'value': <String>['https://en.wikipedia.org/wiki/Claude_Shannon'],
      },
      'website': <String, dynamic>{'value': 'https://example.com'},
      '_sources': <String, dynamic>{
        's1': 'https://en.wikipedia.org/wiki/Claude_Shannon',
      },
    });

    final profile = AutumnProfileSchema.tryParse(row, outputKind: 'person');
    expect(profile, isNotNull);
    expect(profile!.name, 'Claude Shannon');
    expect(profile.initials, 'CS');
    expect(profile.headline, 'Father of information theory');
    expect(profile.imageUrl, '/dev/profile_claude_shannon.png');
    expect(profile.location, 'Cambridge, Massachusetts');
    expect(profile.about, 'Mathematician and engineer.');
    expect(profile.experience, hasLength(2));
    expect(profile.education, contains('MIT'));
    expect(profile.highlights.single, contains('Communication'));
    expect(profile.links.single, contains('wikipedia.org'));
    expect(profile.extras, isEmpty);
  });

  test('person kind accepts a minimal name row', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Solo Person'},
    });

    final profile = AutumnProfileSchema.tryParse(row, outputKind: 'person');
    expect(profile, isNotNull);
    expect(profile!.name, 'Solo Person');
    expect(profile.headline, isNull);
    expect(profile.experience, isEmpty);
  });

  test('does not treat research/company rows as profiles', () {
    final company = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs'},
      'description': <String, dynamic>{'value': 'Serverless GPUs'},
      'location': <String, dynamic>{'value': 'New York, NY'},
      'stage': <String, dynamic>{'value': 'Series B'},
      'website': <String, dynamic>{'value': 'https://modal.com'},
    });

    expect(AutumnProfileSchema.tryParse(company), isNull);

    final companyWithHeadline = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs'},
      'headline': <String, dynamic>{'value': 'Serverless GPUs'},
    });
    expect(
      AutumnProfileSchema.tryParse(companyWithHeadline, outputKind: 'research'),
      isNull,
    );
    expect(
      AutumnProfileSchema.tryParse(companyWithHeadline, outputKind: 'company'),
      isNull,
    );
  });

  test('keeps unknown profile fields as extras', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Ada Lovelace'},
      'image_url': <String, dynamic>{'value': '/dev/ada.png'},
      'born': <String, dynamic>{'value': '1815'},
    });

    final profile = AutumnProfileSchema.tryParse(row);
    expect(profile, isNotNull);
    expect(profile!.extras, hasLength(1));
    expect(profile.extras.single.label, 'Born');
    expect(profile.extras.single.value, '1815');
  });
}
