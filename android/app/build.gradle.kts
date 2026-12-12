import java.util.Properties
plugins {
    id("com.android.application")
   
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}
// Upload-key settings: alias and keystore path come from android/key.properties
// (git-ignored); the password comes from the CHESSPROVE_STORE_PASSWORD variable.
val keyProperties = Properties().apply {
    val propertiesFile = rootProject.file("key.properties")
    if (propertiesFile.exists()) propertiesFile.inputStream().use { load(it) }
}
val releaseStorePassword: String? = System.getenv("CHESSPROVE_STORE_PASSWORD")
val hasReleaseKey =
    keyProperties.containsKey("keyAlias") &&
    keyProperties.containsKey("storeFile") &&
    !releaseStorePassword.isNullOrEmpty()

android {
    namespace = "com.vimarisoft.chessprove"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    //ndkVersion = "28.2.13676358"
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

      signingConfigs {
        // Defined only when the key settings and the password are all available.
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = releaseStorePassword
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = releaseStorePassword
            }
        }
    } 

    defaultConfig {
        applicationId = "com.vimarisoft.chessprove"
        minSdk =maxOf(flutter.minSdkVersion.toInt(), 24)
        
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
             // Signs with the upload key when available; otherwise falls back to
           // the debug key so `flutter run --release` keeps working.
           signingConfig =
                signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
            ndk {
                debugSymbolLevel = "SYMBOL_TABLE"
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
