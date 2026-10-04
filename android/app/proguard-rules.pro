# BudgetWise release R8/ProGuard rules.
#
# This file is AUTO-DISCOVERED by the Flutter Gradle plugin: when
# android/app/proguard-rules.pro exists, the plugin appends it to the release
# build's rules after proguard-android-optimize.txt and Flutter's own
# flutter_proguard_rules.pro (which keeps the GeneratedPluginRegistrant).
# Do NOT add an explicit proguardFiles(...) call in build.gradle.kts — the
# AGP setter form REPLACES the plugin-injected rules (including this file),
# which strips the plugin registrant and crashes the app at launch.

# ---------------------------------------------------------------------------
# ML Kit text recognition (google_mlkit_text_recognition ^0.17.1).
# The plugin reaches recognizer classes via reflection and the OCR result
# model is only referenced reflectively, so R8 must not strip or rename them.
# ---------------------------------------------------------------------------
-keep class com.google.mlkit.** { *; }
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google_mlkit_text_recognition.** { *; }

# The plugin compiles against the optional script recognizers (chinese,
# devanagari, japanese, korean) as compileOnly — they are never bundled in
# the app. BudgetWise only uses the Latin recognizer (TextRecognizer()), so
# silence R8's missing-class warnings for the unbundled scripts instead of
# keeping them.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ---------------------------------------------------------------------------
# flutter_secure_storage: EncryptedSharedPreferences backing (androidx).
# The plugin's AAR already ships consumer ProGuard rules; this is
# belt-and-braces so the androidx.security.crypto backing survives shrinking.
# ---------------------------------------------------------------------------
-keep class androidx.security.crypto.** { *; }

# ---------------------------------------------------------------------------
# Drift (sqlite3 / SQLCipher): nothing to keep.
# Drift is pure Dart — the Dart AOT compiler handles its code, not R8, so no
# Java/Kotlin keep rules apply. The native libsqlite3/SQLCipher .so files are
# unaffected by R8 (native library packaging is separate from code shrinking).
# ---------------------------------------------------------------------------
