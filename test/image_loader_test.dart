import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/services/images/image_loader.dart';

void main() {
  test('resolveAppAssetUri keeps canned asset paths under the app base', () {
    final base = Uri.parse('https://hub.example/apps/autumn/index.html');
    expect(
      resolveAppAssetUri('/dev/profile_claude_shannon.png', base: base)
          .toString(),
      'https://hub.example/apps/autumn/dev/profile_claude_shannon.png',
    );
    expect(
      resolveAppAssetUri('dev/profile_claude_shannon.png', base: base)
          .toString(),
      'https://hub.example/apps/autumn/dev/profile_claude_shannon.png',
    );
    expect(
      resolveAppAssetUri('https://cdn.example/photo.png', base: base)
          .toString(),
      'https://cdn.example/photo.png',
    );
    expect(
      resolveAppAssetUri('//cdn.example/photo.png', base: base).toString(),
      'https://cdn.example/photo.png',
    );
    expect(
      resolveAppAssetUris('/dev/profile.png', base: base).map((uri) => uri.path),
      <String>['/apps/autumn/dev/profile.png', '/dev/profile.png'],
    );
  });
}
