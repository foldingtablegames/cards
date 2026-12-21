import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing. Put the upload key's details in android/key.properties
// (git-ignored; see docs/android-development.md). Without it, `play` release
// builds fall back to the debug key so `flutter run --release` still works
// locally, and `fdroid` release builds come out unsigned, which is what
// F-Droid's build server expects (it signs them itself).
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKey = keystorePropertiesFile.exists()
if (hasReleaseKey) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    // Store ids can never change after the first upload to Google Play.
    // Matches the iOS bundle id (see plans/mobile-app-plan.md).
    namespace = "com.foldingtablegames.cards"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.foldingtablegames.cards"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // From `version:` in pubspec.yaml (name+code).
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "Folding Table"
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    // One flavor per store (issue #99, plans/mobile-app-plan.md), both with
    // the same application id. Flutter commands need `--flavor play` or
    // `--flavor fdroid`. F-Droid builds `fdroid` from source, so it must never
    // pull in Google Play services, Firebase or any other closed library:
    // add store-only Android libraries as `playImplementation(...)`, never
    // `implementation(...)`, and keep store-only Flutter plugins out of
    // pubspec.yaml (see docs/android-development.md).
    flavorDimensions += "store"
    productFlavors {
        create("play") {
            dimension = "store"
            // Android Studio's own Gradle runs pick this one.
            isDefault = true
            signingConfig =
                if (hasReleaseKey) signingConfigs.getByName("release")
                else signingConfigs.getByName("debug")
        }
        create("fdroid") {
            dimension = "store"
            signingConfig =
                if (hasReleaseKey) signingConfigs.getByName("release") else null
        }
    }

    // AGP adds an encrypted "dependency metadata" block, readable only by
    // Google, to APKs. F-Droid's scanner rejects it, and Play reads it from
    // the app bundle, so leave it out of APKs only.
    dependenciesInfo {
        includeInApk = false
        includeInBundle = true
    }

    buildTypes {
        debug {
            // Lets a debug build sit next to a store build on one device.
            applicationIdSuffix = ".debug"
            manifestPlaceholders["appLabel"] = "Folding Table (dev)"
        }
        // Release builds take their signing from the flavor above; setting
        // one here would override both flavors.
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
