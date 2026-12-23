import 'dart:typed_data';

import 'package:http/http.dart' as http;

abstract class ImageLoader {
  Future<Uint8List?> load(String url);
  void dispose();
}

/// Resolves app-relative asset paths (including canned `/dev/...` paths)
/// against the app base URL so packaged builds served under a path still find
/// the bundled fixtures and images.
List<Uri> resolveAppAssetUris(String url, {Uri? base}) {
  final trimmed = url.trim();
  final origin = base ?? Uri.base;
  if (trimmed.startsWith('/') && !trimmed.startsWith('//')) {
    final relative = origin.resolve(trimmed.substring(1));
    final root = origin.resolve(trimmed);
    if (relative == root) return <Uri>[relative];
    return <Uri>[relative, root];
  }
  return <Uri>[origin.resolve(trimmed)];
}

Uri resolveAppAssetUri(String url, {Uri? base}) =>
    resolveAppAssetUris(url, base: base).first;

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
    for (final uri in resolveAppAssetUris(key)) {
      try {
        final response = await _client.get(uri);
        if (response.statusCode < 200 || response.statusCode >= 300) continue;
        final bytes = response.bodyBytes;
        if (bytes.isEmpty) continue;
        _cache[key] = bytes;
        return bytes;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  @override
  void dispose() => _client.close();
}
