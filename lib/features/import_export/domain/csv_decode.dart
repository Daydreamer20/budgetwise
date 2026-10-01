import 'dart:convert';

/// Decodes raw import-file bytes into text.
///
/// - Strips a leading UTF-8 BOM when present.
/// - Decodes as UTF-8 (strict); on failure falls back to latin-1
///   (ISO-8859-1), where every byte maps to a code point so decoding
///   cannot fail.
/// - Normalizes line endings: CRLF and lone CR become LF.
///
/// Pure Dart — no Flutter imports.
String decodeImportBytes(List<int> bytes) {
  var data = bytes;
  if (data.length >= 3 &&
      data[0] == 0xEF &&
      data[1] == 0xBB &&
      data[2] == 0xBF) {
    data = data.sublist(3);
  }
  String text;
  try {
    text = utf8.decode(data, allowMalformed: false);
  } on FormatException {
    text = latin1.decode(data);
  }
  return text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
}
