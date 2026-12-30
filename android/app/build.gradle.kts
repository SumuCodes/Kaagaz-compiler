import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingProperties = Properties()
val signingPropertiesFile = rootProject.file("key.properties")
if (signingPropertiesFile.exists()) {
    signingPropertiesFile.inputStream().use { signingProperties.load(it) }
}

fun requiredSigningProperty(name: String): String? =
    signingProperties.getProperty(name)?.takeIf { it.isNotBlank() }

val releaseSigningValues = listOf(
    requiredSigningProperty("storeFile"),
    requiredSigningProperty("keyAlias"),
    requiredSigningProperty("storePassword"),
    requiredSigningProperty("keyPassword"),
)
val releaseSigningConfigured = releaseSigningValues.all { it != null }

android {
    namespace = "com.kaagaz.compiler"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.kaagaz.compiler"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            if (releaseSigningConfigured) {
                signingConfig = signingConfigs.create("productionRelease") {
                    storeFile = rootProject.file(releaseSigningValues[0]!!)
                    keyAlias = releaseSigningValues[1]
                    storePassword = releaseSigningValues[2]
                    keyPassword = releaseSigningValues[3]
                }
            }
        }
    }
}

gradle.taskGraph.whenReady {
    val releaseTasksRequested = allTasks.any { task ->
        task.name.contains("Release") &&
            (task.name.startsWith("assemble") || task.name.startsWith("bundle"))
    }
    if (releaseTasksRequested && !releaseSigningConfigured) {
        throw GradleException(
            "Release signing is not configured. Create android/key.properties from android/key.properties.example and provide a private release keystore.",
        )
    }
}

dependencies {
    implementation("com.google.mlkit:text-recognition-devanagari:16.0.1")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
