import java.util.Base64
import com.android.build.api.dsl.ApplicationExtension
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Flutter forwards --dart-define values as comma-separated base64 strings.
val trial = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",").any { String(Base64.getDecoder().decode(it), Charsets.UTF_8) == "PATHCLEAR_TRIAL=true" }

extensions.configure<ApplicationExtension>("android") {
    namespace = "com.pathclear.pathclear"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.pathclear.pathclear"
        if (trial) {
            applicationIdSuffix = ".trial"
            versionNameSuffix = "-trial3"
        }
        manifestPlaceholders["launcherName"] = if (trial) "PathClear Test" else "PathClear"
        manifestPlaceholders["launcherIcon"] = if (trial) "@drawable/ic_trial" else "@drawable/ic_pathclear"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
