import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:autumn_g2/services/autumn/autumn_credits.dart';
import 'package:autumn_g2/services/autumn/autumn_models.dart';

void main() {
  test('parses credits response fields', () {
    final credits = AutumnCredits.fromJson(<String, dynamic>{
      'plan': 'pro',
      'unlimited': false,
      'credits_remaining': 4000,
      'credits_used': 1000,
      'credits_total': 5000,
      'monthly_credits': 5000,
      'billing_reset_at': '2027-01-01T00:00:00Z',
      'user_id': 'user_123',
      'email': 'dev@example.com',
    });

    expect(credits.plan, 'pro');
    expect(credits.unlimited, isFalse);
    expect(credits.creditsRemaining, 4000);
    expect(credits.creditsUsed, 1000);
    expect(credits.creditsTotal, 5000);
    expect(credits.monthlyCredits, 5000);
    expect(credits.billingResetAt, DateTime.utc(2027, 1, 1));
    expect(credits.userId, 'user_123');
    expect(credits.email, 'dev@example.com');
    expect(credits.hasUsage, isTrue);
  });

  test('fetches credits with the API key header', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode(<String, dynamic>{
          'plan': 'free',
          'unlimited': false,
          'credits_remaining': 250,
          'credits_used': 50,
          'credits_total': 300,
          'user_id': 'user_1',
        }),
        200,
      );
    });
    final api = HttpAutumnCreditsApi(client: client);

    final credits = await api.fetch('autumn_test_key');

    expect(captured.url.toString(), 'https://autumn-g2-proxy.roadview.workers.dev/credits');
    expect(captured.headers['X-API-Key'], 'autumn_test_key');
    expect(credits.creditsRemaining, 250);
    expect(credits.creditsUsed, 50);
    expect(credits.creditsTotal, 300);
    api.dispose();
  });

  test('surfaces Autumn API error messages', () async {
    final client = MockClient((_) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'error': 'unauthorized',
          'message': 'Missing or invalid credentials.',
          'retryable': false,
          'request_id': 'req_1',
        }),
        401,
      );
    });
    final api = HttpAutumnCreditsApi(client: client);

    await expectLater(
      api.fetch('bad_key'),
      throwsA(
        isA<AutumnException>().having(
          (e) => e.message,
          'message',
          contains('Missing or invalid credentials.'),
        ),
      ),
    );
    api.dispose();
  });

  test('resolves remaining/total and usage bar fractions', () {
    final withAll = AutumnCredits.fromJson(<String, dynamic>{
      'unlimited': false,
      'credits_remaining': 4000,
      'credits_used': 1000,
      'credits_total': 5000,
      'user_id': 'user_1',
    });
    expect(withAll.resolvedRemaining, 4000);
    expect(withAll.resolvedTotal, 5000);
    expect(withAll.remainingFraction, closeTo(0.8, 0.0001));

    final derived = AutumnCredits.fromJson(<String, dynamic>{
      'unlimited': false,
      'credits_used': 1000,
      'credits_total': 5000,
      'user_id': 'user_1',
    });
    expect(derived.resolvedRemaining, 4000);
    expect(derived.remainingFraction, closeTo(0.8, 0.0001));

    final monthly = AutumnCredits.fromJson(<String, dynamic>{
      'unlimited': false,
      'monthly_credits': 1000,
      'user_id': 'user_1',
    });
    expect(monthly.resolvedTotal, 1000);
    expect(monthly.remainingFraction, isNull);

    final unlimited = AutumnCredits.fromJson(<String, dynamic>{
      'unlimited': true,
      'user_id': 'user_1',
    });
    expect(unlimited.resolvedRemaining, isNull);
    expect(unlimited.remainingFraction, 1.0);

    final empty = AutumnCredits.fromJson(<String, dynamic>{
      'unlimited': false,
      'user_id': 'user_1',
    });
    expect(empty.resolvedTotal, isNull);
    expect(empty.remainingFraction, isNull);
  });
}
