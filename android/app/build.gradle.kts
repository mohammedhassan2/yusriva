plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseStoreFile = providers.environmentVariable("YUSRIVA_ANDROID_STORE_FILE").orNull
val releaseStorePassword = providers.environmentVariable("YUSRIVA_ANDROID_STORE_PASSWORD").orNull
require((releaseStoreFile == null) == (releaseStorePassword == null)) {
    "Provide both Yusriva release signing inputs or neither."
}

android {
    namespace = "org.yusriva.yusriva"
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        multiDexEnabled = true
        applicationId = "org.yusriva.yusriva"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val officialSigning = if (releaseStoreFile != null) signingConfigs.create("official") {
        storeFile = file(releaseStoreFile)
        storeType = "PKCS12"
        storePassword = releaseStorePassword
        keyAlias = "release"
        keyPassword = releaseStorePassword
    } else null

    buildTypes {
        release {
            // A local developer build is installable with the debug key.
            // Official packaging requires the permanent signing inputs.
            signingConfig = officialSigning ?: signingConfigs.getByName("debug")
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
