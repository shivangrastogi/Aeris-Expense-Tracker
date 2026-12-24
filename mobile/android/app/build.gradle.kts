import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // Standard Flutter plugin
    id("dev.flutter.flutter-gradle-plugin")
    // FlutterFire requires this — added after `flutterfire configure`
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
}

// Release signing: put your upload key's details in android/key.properties
// (git-ignored — never commit it):
//   storePassword=…
//   keyPassword=…
//   keyAlias=upload
//   storeFile=/absolute/path/to/upload-keystore.jks
// The verification workflow opts into debug signing for its build check.
val allowDebugReleaseSigning = providers.gradleProperty("AERIS_ALLOW_DEBUG_RELEASE_SIGNING")
    .map { it == "true" }.orElse(false)
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.aeris.expense"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        // Required by flutter_local_notifications
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    defaultConfig {
        applicationId = "com.aeris.expense"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (allowDebugReleaseSigning.get())
                signingConfigs.getByName("debug")
            else if (keystorePropertiesFile.exists())
                signingConfigs.getByName("release")
            else null
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

val verifyReleaseSigning by tasks.registering {
    doLast {
        if (!keystorePropertiesFile.isFile && !allowDebugReleaseSigning.get()) {
            throw GradleException(
                "Release signing requires android/key.properties and an upload keystore."
            )
        }
    }
}

tasks.configureEach {
    if (name == "preReleaseBuild") dependsOn(verifyReleaseSigning)
}

flutter {
    source = "../.."
}

// Text recognition: swap the plugin's bundled ML Kit model (~11 MB per CPU
// type) for the Google Play services one (same API, model downloaded once).
configurations.all {
    exclude(group = "com.google.mlkit", module = "text-recognition")
}

dependencies {
    implementation("com.google.android.gms:play-services-mlkit-text-recognition:19.0.1")
    // Hindi (Devanagari) notes and bills — also from Play services.
    implementation("com.google.android.gms:play-services-mlkit-text-recognition-devanagari:16.0.1")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Home-screen widgets refresh in the background (WidgetRefreshWorker).
    implementation("androidx.work:work-runtime-ktx:2.11.2")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("com.google.android.material:material:1.12.0")
}
