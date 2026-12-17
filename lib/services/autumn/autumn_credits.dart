import 'dart:convert';

import 'package:http/http.dart' as http;

import 'autumn_models.dart';

abstract class AutumnCreditsApi {
  Future<AutumnCredits> fetch(String apiKey);
  void dispose();
}

class HttpAutumnCreditsApi implements AutumnCreditsApi {
  static const _base = 'https://api.autumn.ai';

  final http.Client _client;

  HttpAutumnCreditsApi({http.Client? client})
      : _client = client ?? http.Client();

  @override
  Future<AutumnCredits> fetch(String apiKey) async {
    late final http.Response response;
    try {
      response = await _client.get(
        Uri.parse('$_base/credits'),
        headers: <String, String>{'X-API-Key': apiKey},
      );
    } on http.ClientException catch (e) {
      throw AutumnException('Could not reach Autumn API (${e.message}).');
    }

    var body = <String, dynamic>{};
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) body = decoded.cast<String, dynamic>();
      } catch (_) {}
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = body['message'] ?? body['error'];
      throw AutumnException(
        'Autumn API error (${response.statusCode}): '
        '${message ?? response.body}',
      );
    }

    return AutumnCredits.fromJson(body);
  }

  @override
  void dispose() => _client.close();
}
