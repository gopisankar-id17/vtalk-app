plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

dependencies {
    // Import the Firebase BoM
    implementation(platform("com.google.firebase:firebase-bom:34.9.0"))

    // Firebase Analytics
    implementation("com.google.firebase:firebase-analytics")
}

android {
    namespace = "com.example.vtalk"

    // FIXED: Hard-code 35 instead of flutter.compileSdkVersion (which defaults to 31).
    // flutter_webrtc requires compileSdk >= 33; 35 is required by path_provider_android.
    compileSdk = 35

    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.example.vtalk"

        // flutter_webrtc requires minSdk >= 21; 23 is fine and already set.
        minSdk = 23

        // FIXED: Hard-code 35 to match compileSdk above.
        targetSdk = 35

        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}