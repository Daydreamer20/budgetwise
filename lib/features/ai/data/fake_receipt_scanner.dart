import 'package:budgetwise/features/ai/domain/receipt_scanner.dart';

/// A test double for [ReceiptScanner].
///
/// Returns [result] (or an empty scan) when [failure] is null, throws
/// [ReceiptScanException] with [failure] otherwise. Records the sources it
/// was asked to scan so tests can assert the source-choice dialog routed
/// correctly.
class FakeReceiptScanner implements ReceiptScanner {
  /// Creates the fake.
  new({this.result, this.failure});

  /// The result to return; defaults to an empty OCR text.
  ReceiptScanResult? result;

  /// The failure to throw, if any.
  ReceiptScanFailure? failure;

  /// Every source passed to [scan], in call order.
  final List<ReceiptImageSource> scannedSources = [];

  @override
  Future<ReceiptScanResult> scan(ReceiptImageSource source) async {
    scannedSources.add(source);
    final failure = this.failure;
    if (failure != null) {
      throw ReceiptScanException(failure);
    }
    return result ?? const ReceiptScanResult(ocrText: '');
  }
}
