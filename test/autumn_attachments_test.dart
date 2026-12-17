import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:autumn_g2/services/autumn/autumn_attachments.dart';

void main() {
  test('accepts the file types Autumn uploads support', () {
    expect(isSupportedAutumnUpload('leads.csv'), isTrue);
    expect(isSupportedAutumnUpload('NOTES.TXT'), isTrue);
    expect(isSupportedAutumnUpload('brief.md'), isTrue);
    expect(isSupportedAutumnUpload('profile.markdown'), isTrue);
    expect(isSupportedAutumnUpload('photo.png'), isFalse);
    expect(isSupportedAutumnUpload('README'), isFalse);
    expect(validateAutumnUpload('leads.csv'), isNull);
    expect(
      validateAutumnUpload('leads.pdf'),
      contains('Unsupported file type'),
    );
  });

  test('rejects files over the 10 MB limit', () {
    expect(
      validateAutumnUpload('leads.csv', size: autumnMaxUploadBytes),
      isNull,
    );
    expect(
      validateAutumnUpload('leads.csv', size: autumnMaxUploadBytes + 1),
      contains('10 MB'),
    );
    final file = AutumnPendingFile(
      name: 'leads.csv',
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
    );
    expect(file.size, 3);
  });
}
