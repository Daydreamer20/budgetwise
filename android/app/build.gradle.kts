plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

import java.util.Properties

// Release signing credentials. Resolution order per value:
//   1. environment variable (BUDGETWISE_KEYSTORE_FILE, BUDGETWISE_KEYSTORE_PASSWORD,
//      BUDGETWISE_KEY_ALIAS, BUDGETWISE_KEY_PASSWORD)
//   2. android/key.properties (see android/key.properties.example; NEVER commit the real one)
// If any value is missing, the release build falls back to the debug signing config
// with a loud configuration-time warning: the AAB still assembles (which is what CI
// proves) but the artifact is NOT uploadable to the Play Console — sign it locally
// with the real upload key first.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

fun credential(envName: String, propertyName: String): String? =
    System.getenv(envName)?.takeIf { it.isNotBlank() }
        ?: keystoreProperties.getProperty(propertyName)?.takeIf { it.isNotBlank() }

val keystorePath = credential("BUDGETWISE_KEYSTORE_FILE", "storeFile")
val keystoreStorePassword = credential("BUDGETWISE_KEYSTORE_PASSWORD", "storePassword")
val keystoreKeyAlias = credential("BUDGETWISE_KEY_ALIAS", "keyAlias")
val keystoreKeyPassword = credential("BUDGETWISE_KEY_PASSWORD", "keyPassword")
val hasReleaseSigning =
    keystorePath != null && keystoreStorePassword != null &&
        keystoreKeyAlias != null && keystoreKeyPassword != null

if (!hasReleaseSigning) {
    logger.lifecycle(
        "WARNING: no release signing credentials found (BUDGETWISE_KEYSTORE_* env " +
            "vars or android/key.properties). Release builds will be signed with " +
            "DEBUG keys — NOT uploadable to the Play Console.",
    )
}

android {
    namespace = "com.daydreamer20.budgetwise"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Required by flutter_local_notifications (core library desugaring).
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.daydreamer20.budgetwise"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // versionCode comes from CI (--build-number = commit count on main);
        // versionName from pubspec via --build-name. See .github/workflows/ci.yml.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (hasReleaseSigning) {
                // Paths from key.properties resolve relative to android/app/;
                // prefer absolute paths (CI uses $RUNNER_TEMP).
                storeFile = file(keystorePath!!)
                storePassword = keystoreStorePassword
                keyAlias = keystoreKeyAlias
                keyPassword = keystoreKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // R8 minification + resource shrinking. The Flutter Gradle plugin
            // already enables both for release builds and auto-includes
            // android/app/proguard-rules.pro when the file exists — the explicit
            // flags here are belt-and-braces. Do NOT add a proguardFiles(...)
            // call here: the AGP setter form replaces the plugin-injected rules
            // (AGP default + Flutter's registrant keep rules), which crashes
            // the app at launch.
            isMinifyEnabled = true
            isShrinkResources = true
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
