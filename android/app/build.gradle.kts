
import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val cmKeystorePath = System.getenv("CM_KEYSTORE_PATH")
val cmStorePassword = System.getenv("CM_KEYSTORE_PASSWORD")
val cmKeyAlias = System.getenv("CM_KEY_ALIAS")
val cmKeyPassword = System.getenv("CM_KEY_PASSWORD")

android {
    namespace = "com.mentor.mentor"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.mentor.mentor"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (!cmKeystorePath.isNullOrBlank()) {
                storeFile = file(cmKeystorePath)
                storePassword = cmStorePassword
                    ?: throw GradleException("Missing CM_KEYSTORE_PASSWORD")
                keyAlias = cmKeyAlias
                    ?: throw GradleException("Missing CM_KEY_ALIAS")
                keyPassword = cmKeyPassword
                    ?: throw GradleException("Missing CM_KEY_PASSWORD")
            } else if (keystorePropertiesFile.exists()) {
                storeFile = file(
                    keystoreProperties["storeFile"] as String
                )
                storePassword =
                    keystoreProperties["storePassword"] as String
                keyAlias =
                    keystoreProperties["keyAlias"] as String
                keyPassword =
                    keystoreProperties["keyPassword"] as String
            } else {
                throw GradleException("Android release keystore not found")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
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
