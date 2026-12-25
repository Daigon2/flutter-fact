import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// P82: Die Release-Signatur kommt aus `android/key.properties`, die nie ins
// Repository gehört (`.gitignore`). Vorlage: `android/key.properties.example`,
// Ablauf in `docs/store/release-builds.md`.
//
// Fehlt die Datei, bricht `bundleRelease` (das AAB für den Store) sofort ab.
// Ein mit dem Debug-Schlüssel signiertes AAB lehnt die Play Console ab, und
// ein stiller Rückfall fiele erst beim Hochladen auf. Ein Release-APK für
// `flutter run --release` baut ohne Datei weiter, mit Debug-Signatur und einer
// lauten Warnung; es ist nur für das eigene Gerät gedacht.
val keystorePropertiesFile: File = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseKey: Boolean = keystorePropertiesFile.exists()
if (hasReleaseKey) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
    val missing =
        listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
            .filter { keystoreProperties.getProperty(it).isNullOrBlank() }
    if (missing.isNotEmpty()) {
        throw GradleException(
            "android/key.properties is missing: ${missing.joinToString()}. " +
                "See android/key.properties.example and docs/store/release-builds.md.",
        )
    }
}

val requestedTasks: List<String> = gradle.startParameter.taskNames
val buildsReleaseBundle: Boolean =
    requestedTasks.any { it.substringAfterLast(':').startsWith("bundle") && it.endsWith("Release") }
val buildsReleaseApk: Boolean =
    requestedTasks.any { it.substringAfterLast(':').startsWith("assemble") && it.endsWith("Release") }

if (!hasReleaseKey && buildsReleaseBundle) {
    throw GradleException(
        "Release bundle refused: android/key.properties not found. " +
            "A store upload must be signed with the upload key, never the debug key. " +
            "Create the file from android/key.properties.example " +
            "(docs/store/release-builds.md).",
    )
}
if (!hasReleaseKey && buildsReleaseApk) {
    logger.warn(
        "\n" + "!".repeat(72) +
            "\nWARNING: android/key.properties not found. This release APK is signed" +
            "\nwith the DEBUG key. Fine for your own device, never for a store upload." +
            "\n" + "!".repeat(72) + "\n",
    )
}

android {
    namespace = "com.factguide.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // P81 (J71): eine Kennung für Android und iOS, nach dem ersten Upload
        // nicht mehr änderbar. Das Schema des Passwort-Rücksprungs ist dieselbe
        // Kennung (AndroidManifest.xml); test/app/app_id_config_test.dart prüft
        // alle Stellen.
        applicationId = "com.factguide.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                // Ein relativer Pfad gilt ab `android/app/`, ein absoluter
                // zeigt auf einen Ordner außerhalb des Repositorys.
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Flutter schaltet beides von selbst ein. Google verlangt es ab
            // 15.02.2027 bei mehr als 10 MB Java- und Kotlin-Code, deshalb
            // steht es hier fest (P148).
            isMinifyEnabled = true
            isShrinkResources = true
            signingConfig =
                if (hasReleaseKey) {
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
