import 'dart:convert';

/// Content hash for import duplicate detection.
///
/// FNV-1a 64 over the canonical
/// `date|amountMinor|accountId|payee|note` string (UTF-8 bytes), rendered
/// as 16 lowercase hex chars.
///
/// A non-cryptographic hash is deliberate: a collision only means a row
/// is *offered* in the "review duplicates" step, never silently dropped —
/// and the wizard lets the user include or exclude each flagged row.
///
/// Pure Dart — no Flutter imports.
String importContentHash({
  required DateTime date,
  required int amountMinor,
  required String accountId,
  String? payee,
  String? note,
}) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  final canonical =
      '$y-$m-$d|$amountMinor|$accountId|${payee ?? ''}|${note ?? ''}';
  // BigInt: the 64-bit FNV constants are not exactly representable as
  // JavaScript doubles, and the hash must be identical on every platform.
  final offsetBasis = BigInt.parse('cbf29ce484222325', radix: 16);
  final prime = BigInt.parse('100000001b3', radix: 16);
  final mask = BigInt.parse('ffffffffffffffff', radix: 16);
  var hash = offsetBasis;
  for (final byte in utf8.encode(canonical)) {
    hash = ((hash ^ BigInt.from(byte)) * prime) & mask;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}
