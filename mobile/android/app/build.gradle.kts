import java.util.Properties
import java.io.FileInputStream
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

val signingProperties = Properties()
val signingFile = rootProject.file("key.properties")
if (signingFile.exists()) signingProperties.load(FileInputStream(signingFile))

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val adTestPreview = providers.gradleProperty("adTestPreview").orNull == "true"
val fullAppAdTest = providers.gradleProperty("fullAppAdTest").orNull == "true"
val readerPreview = providers.gradleProperty("readerPreview").orNull == "true"
val entryPoint = providers.gradleProperty("target").orNull.orEmpty()
if (entryPoint.endsWith("main_ad_test.dart") && !adTestPreview) {
    throw GradleException("Build the isolated ad preview with tool/build_ad_preview.sh")
}
if (entryPoint.endsWith("main_full_ad_test.dart") && !fullAppAdTest) {
    throw GradleException("Build the full-app test with tool/build_full_ad_test.sh")
}

android {
    namespace = "rw.rcasda.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = when {
            readerPreview -> "rw.rcasda.app.preview"
            adTestPreview -> "rw.rcasda.app.adtest"
            else -> "rw.rcasda.app"
        }
        manifestPlaceholders["appLabel"] = when {
            readerPreview -> "SabbathLight Preview"
            adTestPreview -> "SabbathLight Ad Test"
            fullAppAdTest -> "SabbathLight Test Ads"
            else -> "SabbathLight"
        }
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = when {
            readerPreview -> "${flutter.versionName}-preview"
            adTestPreview -> "${flutter.versionName}-adtest"
            else -> flutter.versionName
        }
    }

    signingConfigs {
        if (signingFile.exists()) create("release") {
            keyAlias = signingProperties["keyAlias"] as String
            keyPassword = signingProperties["keyPassword"] as String
            storeFile = file(signingProperties["storeFile"] as String)
            storePassword = signingProperties["storePassword"] as String
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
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
