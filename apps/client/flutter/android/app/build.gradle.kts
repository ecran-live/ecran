plugins {
    id("com.android.application")
    // Flutter's own plugin is applied after Android's.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "live.ecran.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "live.ecran.app"
        // The oldest Android the app installs on is 10.
        minSdk = 29
        // Said as a number, and not as Flutter's own: an app that targets
        // 37 is refused the home's network until a person grants it.
        targetSdk = 36
        // Both are what `pubspec.yaml` says.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // No key of a store's is here: a release build is signed with
            // the debug key of whoever builds it, and is for that person's
            // own device.
            signingConfig = signingConfigs.getByName("debug")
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
