import java.io.FileInputStream
import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// A dev build (a --dart-define=API_BASE_URL other than the live one) reports to the dev Firebase
// project, by the same rule as lib/firebase_options.dart (ADR 050). The Google Services plugin
// reads src/<build type>/google-services.json before google-services.json, so dev builds get a
// generated copy there (git-ignored) and live builds make sure none is left behind.
val apiBaseUrl = (project.findProperty("dart-defines") as String?).orEmpty().split(",")
    .filter { it.isNotEmpty() }
    .map { String(Base64.getDecoder().decode(it)) }
    .firstOrNull { it.startsWith("API_BASE_URL=") }?.substringAfter("=").orEmpty()
val isDevBuild = apiBaseUrl.isNotEmpty() && apiBaseUrl != "https://backend.auraarenaplay.com/api/v1"
listOf("debug", "profile", "release").forEach { buildType ->
    val generated = file("src/$buildType/google-services.json")
    if (isDevBuild) {
        file("google-services.dev.json").copyTo(generated, overwrite = true)
    } else {
        generated.delete()
    }
}

android {
    namespace = "com.onadsgroup.auraapp"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.onadsgroup.auraapp"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Falls back to the debug key when no android/key.properties is present
            // (e.g. a fresh local checkout), so `flutter run --release` keeps working.
            // CI/release builds must supply android/key.properties.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Play install referrer (Founding Creator links, backend ADR 182): a fresh install from
    // the /founders page carries the invite code and the source into sign-up.
    implementation("com.android.installreferrer:installreferrer:2.2")
}
