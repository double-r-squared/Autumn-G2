import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/services/autumn/autumn_models.dart';
import 'package:autumn_g2/services/autumn/company_schema.dart';

void main() {
  test('maps company logo, location, description and initials', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Modal Labs'},
      'logo_url': <String, dynamic>{'value': '/dev/logo_modal.png'},
      'location': <String, dynamic>{'value': 'New York, NY'},
      'description': <String, dynamic>{
        'value': 'Serverless GPU compute for AI inference and training.',
      },
      'website': <String, dynamic>{'value': 'https://modal.com'},
    });

    final company = AutumnCompanySchema.parse(row, outputKind: 'company');
    expect(company.name, 'Modal Labs');
    expect(company.logoUrl, '/dev/logo_modal.png');
    expect(company.location, 'New York, NY');
    expect(
      company.description,
      'Serverless GPU compute for AI inference and training.',
    );
    expect(company.initials, 'ML');
    expect(AutumnCompanySchema.isLogoKey('logo_url'), isTrue);
    expect(AutumnCompanySchema.isLogoKey('logoUrl'), isTrue);
    expect(AutumnCompanySchema.isLogoKey('description'), isFalse);
    expect(AutumnCompanySchema.isNameKey('name'), isTrue);
    expect(AutumnCompanySchema.isNameKey('company_name'), isTrue);
    expect(AutumnCompanySchema.isNameKey('description'), isFalse);
  });

  test('accepts shared image aliases and falls back for description', () {
    final row = AutumnRow.fromJson(<String, dynamic>{
      'name': <String, dynamic>{'value': 'Together AI'},
      'company_logo': <String, dynamic>{'value': '/dev/logo_together.png'},
      'stage': <String, dynamic>{'value': 'Series B'},
      'website': <String, dynamic>{'value': 'https://together.ai'},
    });

    final company = AutumnCompanySchema.parse(row);
    expect(company.logoUrl, '/dev/logo_together.png');
    expect(company.location, isNull);
    expect(company.subtitle, 'Stage: Series B');
    expect(company.description, 'Stage: Series B');
    expect(company.description, isNot(contains('company_logo')));
    expect(company.initials, 'TA');
  });
}
