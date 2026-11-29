import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing material is injected by CI at build time and never committed.
// Debug builds keep the standard Android debug keystore.
val releaseSigningEnv = mapOf(
    "ANDROID_KEYSTORE_PATH" to System.getenv("ANDROID_KEYSTORE_PATH"),
    "ANDROID_KEYSTORE_PASSWORD" to System.getenv("ANDROID_KEYSTORE_PASSWORD"),
    "ANDROID_KEY_ALIAS" to System.getenv("ANDROID_KEY_ALIAS"),
    "ANDROID_KEY_PASSWORD" to System.getenv("ANDROID_KEY_PASSWORD"),
)
val releaseSigningConfigured = releaseSigningEnv.values.all { !it.isNullOrBlank() }
val releaseKeystoreFile = releaseSigningEnv["ANDROID_KEYSTORE_PATH"]
    ?.takeUnless { it.isNullOrBlank() }
    ?.let { rootProject.file(it) }

// Fail fast (before any signing task) when a release task is requested without a
// complete signing environment. Debug tasks never reach this check.
val requestedReleaseTask = gradle.startParameter.taskNames.any {
    it.contains("Release", ignoreCase = true)
}
if (requestedReleaseTask && !releaseSigningConfigured) {
    val missing = releaseSigningEnv.filter { it.value.isNullOrBlank() }.keys.toList()
    throw GradleException(
        "Release signing is not configured; missing environment variables: " +
            "${missing.joinToString(", ")}. Release builds must never fall back to the debug key."
    )
}

android {
    namespace = "com.easyfleet.transporter"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.easyfleet.transporter"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 29
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Empty when the environment is incomplete; the release validation task
        // below fails the build before an unsigned or debug-signed APK is made.
        create("release") {
            if (releaseSigningConfigured) {
                storeFile = releaseKeystoreFile
                storePassword = releaseSigningEnv["ANDROID_KEYSTORE_PASSWORD"]
                keyAlias = releaseSigningEnv["ANDROID_KEY_ALIAS"]
                keyPassword = releaseSigningEnv["ANDROID_KEY_PASSWORD"]
            }
        }
    }

    buildTypes {
        release {
            // No debug-key fallback: release always resolves the release config.
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

// Execution-time guard for release tasks invoked indirectly (for example by a
// build script that passes a qualified task name).
val validateReleaseSigning = tasks.register("validateReleaseSigning") {
    group = "verification"
    description =
        "Fail a release build unless its signing environment and keystore are present."
    doLast {
        val missing = releaseSigningEnv.filter { it.value.isNullOrBlank() }.keys.toList()
        require(missing.isEmpty()) {
            "Release signing is not configured; missing environment variables: " +
                "${missing.joinToString(", ")}. " +
                "Release builds must never fall back to the debug key."
        }
        val keystore = requireNotNull(releaseKeystoreFile) {
            "ANDROID_KEYSTORE_PATH must point to a keystore file."
        }
        require(keystore.isFile) {
            "ANDROID_KEYSTORE_PATH does not point to a file: ${keystore.absolutePath}"
        }
    }
}

tasks.matching { it.name == "validateSigningRelease" }.configureEach {
    dependsOn(validateReleaseSigning)
}
tasks.matching { it.name == "assembleRelease" || it.name == "bundleRelease" }
    .configureEach {
        dependsOn(validateReleaseSigning)
    }

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
