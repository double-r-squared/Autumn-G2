import 'dart:typed_data';

class AutumnPendingFile {
  final String name;
  final Uint8List bytes;

  const AutumnPendingFile({required this.name, required this.bytes});

  int get size => bytes.length;
}

const Set<String> autumnUploadExtensions = <String>{
  'csv',
  'txt',
  'md',
  'markdown',
};

const int autumnMaxUploadBytes = 10 * 1024 * 1024;

bool isSupportedAutumnUpload(String filename) {
  final dot = filename.lastIndexOf('.');
  if (dot < 0 || dot == filename.length - 1) return false;
  return autumnUploadExtensions.contains(filename.substring(dot + 1).toLowerCase());
}

String? validateAutumnUpload(String filename, {int? size}) {
  final clean = filename.trim();
  if (clean.isEmpty) return 'Choose a file to attach.';
  if (!isSupportedAutumnUpload(clean)) {
    return 'Unsupported file type. Use .csv, .txt, .md, or .markdown.';
  }
  if (size != null && size > autumnMaxUploadBytes) {
    return 'File is over the 10 MB limit.';
  }
  return null;
}
