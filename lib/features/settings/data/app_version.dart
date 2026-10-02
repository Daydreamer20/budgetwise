import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The app's version string (`"<version> (<buildNumber>)"`) for the
/// About screen, read from the platform bundle.
///
/// A provider (rather than a direct `PackageInfo.fromPlatform()` call in
/// the widget) so tests can override it without platform channels.
final FutureProvider<String> appVersionProvider = FutureProvider<String>((
  ref,
) async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version} (${info.buildNumber})';
});
