import 'dart:typed_data';

import 'package:http/http.dart' as http;

abstract class ImageLoader {
  Future<Uint8List?> load(String url);
  void dispose();
}

/// Resolves app-relative asset paths (including canned `/dev/...` paths)
/// against the app base URL so packaged builds served under a path still find
/// the bundled fixtures and images.
Uri resolveAppAssetUri(String url, {Uri? base}) {
  final trimmed = url.trim();
  final origin = base ?? Uri.base;
  if (trimmed.startsWith('/') && !trimmed.startsWith('//')) {
    return origin.resolve(trimmed.substring(1));
  }
  return origin.resolve(trimmed);
}

class HttpImageLoader implements ImageLoader {
  final http.Client _client;
  final Map<String, Uint8List> _cache = <String, Uint8List>{};

  HttpImageLoader({http.Client? client}) : _client = client ?? http.Client();

  @override
  Future<Uint8List?> load(String url) async {
    final key = url.trim();
    if (key.isEmpty) return null;
    final cached = _cache[key];
    if (cached != null) return cached;
    try {
      final response = await _client.get(resolveAppAssetUri(key));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final bytes = response.bodyBytes;
      if (bytes.isEmpty) return null;
      _cache[key] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() => _client.close();
}
