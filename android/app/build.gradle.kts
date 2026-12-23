import java.net.URI
import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.summarizeai.summarizeai"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.summarizeai.summarizeai"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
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

dependencies {
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("junit:junit:4.13.2")
}

flutter {
    source = "../.."
}

// Flutter communicates --dart-define values through this Gradle property.
val phoneApiDefines = providers.gradleProperty("dart-defines")
val verifyReleaseApiEndpoint = tasks.register("verifyReleaseApiEndpoint") {
    doLast {
        val apiUrl = phoneApiDefines.orNull.orEmpty().split(',')
            .filter { it.isNotEmpty() }
            .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
            .lastOrNull { it.startsWith("API_BASE_URL=") }
            ?.substringAfter('=')
        val uri = apiUrl?.let { runCatching { URI(it) }.getOrNull() }
        val host = uri?.host?.lowercase()?.trimEnd('.')
        check(uri?.scheme == "https" && host != null && '.' in host &&
            host !in setOf("10.0.2.2", "10.0.3.2", "0.0.0.0") && !host.startsWith("127.") &&
            !host.endsWith(".localhost") && uri.userInfo == null && uri.query == null && uri.fragment == null &&
            uri.path.trimEnd('/').endsWith("/api/v1")) {
            "Android release builds require the hosted FastAPI URL. Set --dart-define=API_BASE_URL=https://<api-host>/api/v1."
        }
    }
}
tasks.matching { it.name.startsWith("compileFlutterBuild") && it.name.endsWith("Release") }.configureEach {
    dependsOn(verifyReleaseApiEndpoint)
}

// Flutter Run and Debug invoke assembleDebug. This task runs even when the
// compiled Flutter sources are up-to-date, and never builds or installs an APK.
if (System.getProperty("os.name").startsWith("Windows", ignoreCase = true)) {
    val prepareAndroidDevelopment = tasks.register<Exec>("prepareAndroidDevelopment") {
        val launcher = rootProject.projectDir.parentFile.resolve("start_defense.ps1")
        commandLine("powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
            launcher.absolutePath, "-PrepareOnly", "-Once")
        onlyIf {
            val configured = phoneApiDefines.orNull.orEmpty().split(',')
                .filter { it.isNotEmpty() }
                .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
                .lastOrNull { it.startsWith("API_BASE_URL=") }?.substringAfter('=')
            configured == null || configured == "http://127.0.0.1:8000/api/v1"
        }
    }
    tasks.matching { it.name.startsWith("compileFlutterBuild") && it.name.endsWith("Debug") }.configureEach {
        dependsOn(prepareAndroidDevelopment)
    }
}
