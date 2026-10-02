import 'package:budgetwise/features/ai/data/fake_receipt_scanner.dart';
import 'package:budgetwise/features/ai/domain/receipt_scanner.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

/// The ML Kit on-device OCR implementation of [ReceiptScanner].
///
/// Camera/photo-library capture goes through `image_picker`; text
/// recognition goes through `google_mlkit_text_recognition` with the Latin
/// script (the bundled Latin model — no network involved). Everything runs
/// on the device; the image never leaves the phone.
///
/// This implementation cannot run on a VM or in widget tests — it needs the
/// native plugin. All app code depends on the [ReceiptScanner] interface,
/// and tests use [FakeReceiptScanner].
class MlKitReceiptScanner implements ReceiptScanner {
  /// Creates the scanner.
  const new();

  @override
  Future<ReceiptScanResult> scan(ReceiptImageSource source) async {
    final file = await _pickImage(source);
    if (file == null) {
      throw const ReceiptScanException(ReceiptScanFailure.cancelled);
    }
    // The default Latin script covers receipts in English and Filipino.
    final recognizer = TextRecognizer();
    try {
      final recognized = await recognizer.processImage(
        InputImage.fromFilePath(file.path),
      );
      return ReceiptScanResult(ocrText: recognized.text);
    } on PlatformException {
      throw const ReceiptScanException(ReceiptScanFailure.ocrFailed);
    } finally {
      // Best-effort release of the native recognizer; a failure here must
      // not mask a successful scan.
      try {
        await recognizer.close();
      } on PlatformException {
        // Best-effort close; documented above.
      }
    }
  }

  /// Picks the image, mapping platform failures to scan failures.
  Future<XFile?> _pickImage(ReceiptImageSource source) async {
    try {
      return await ImagePicker().pickImage(
        source: source == ReceiptImageSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        // Receipts are text-dense; 1920px is plenty for OCR and keeps the
        // image small enough for the recognizer to run fast.
        maxWidth: 1920,
        imageQuality: 85,
      );
    } on PlatformException catch (e) {
      // image_picker reports denied permissions with these codes.
      if (e.code == 'camera_access_denied' ||
          e.code == 'photo_access_denied' ||
          e.code == 'camera_access_restricted' ||
          e.code == 'photo_access_restricted') {
        throw const ReceiptScanException(ReceiptScanFailure.permissionDenied);
      }
      throw const ReceiptScanException(ReceiptScanFailure.unavailable);
    }
  }
}
