/// A receipt scanner: picks a receipt image and returns its OCR text.
///
/// The ML Kit OCR implementation lives behind this interface so every
/// consumer (the quick-add sheet, widgets tests) stays testable without
/// a device or camera. Scanning is on-device only — the image never
/// leaves the phone.
library;

/// Design notes:
/// - The caller chooses the image source; the implementation maps
///   source-specific failures (denied permission, missing camera)
///   to [ReceiptScanException].
/// - A null image pick (the user backs out) is [ReceiptScanFailure.cancelled];
///   callers should treat it as "do nothing".
enum ReceiptImageSource {
  /// A fresh photo from the device camera.
  camera,

  /// An existing image from the photo library.
  gallery,
}

/// How a receipt scan can fail.
enum ReceiptScanFailure {
  /// The user backed out of the image picker without choosing an image.
  cancelled,

  /// The OS denied camera or photo-library permission.
  permissionDenied,

  /// No camera is available, or the image could not be read.
  unavailable,

  /// OCR itself failed (e.g. the on-device model is not available yet).
  ocrFailed,
}

/// Thrown by [ReceiptScanner.scan].
class ReceiptScanException implements Exception {
  /// Creates the exception for [failure].
  const new(this.failure);

  /// What went wrong.
  final ReceiptScanFailure failure;

  @override
  String toString() => 'ReceiptScanException($failure)';
}

/// The successful result of a receipt scan.
class ReceiptScanResult {
  /// Creates the result with the recognized text.
  const new({required this.ocrText});

  /// The full OCR text, line-separated. May be empty when nothing was
  /// recognized — the caller decides how to present that.
  final String ocrText;
}

/// Picks a receipt image and recognizes its text, on-device.
///
/// Never throws anything but [ReceiptScanException].
abstract interface class ReceiptScanner {
  /// Scans a receipt from [source], returning its OCR text.
  ///
  /// Throws [ReceiptScanException] on failure.
  Future<ReceiptScanResult> scan(ReceiptImageSource source);
}
