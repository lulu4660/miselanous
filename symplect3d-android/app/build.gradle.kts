plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

// -Pabi=x86_64 pour l'émulateur. Un téléphone actuel est en arm64-v8a.
val abi = providers.gradleProperty("abi").getOrElse("arm64-v8a")

android {
    namespace = "fr.portage.symplect3d"
    compileSdk = 36
    defaultConfig {
        applicationId = "fr.portage.symplect3d"
        minSdk = 29
        targetSdk = 36
        versionCode = 1
        versionName = "0.6.1-android.1"
        ndk { abiFilters += abi }
    }
    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard.pro")
            // Signature locale : à remplacer par une vraie clé pour une diffusion publique.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures { compose = true; buildConfig = true }
    // Les programmes du moteur doivent être extraits à l'installation pour pouvoir être lancés.
    packaging { jniLibs { useLegacyPackaging = true } }
}

kotlin { compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17) } }

dependencies {
    implementation(platform("androidx.compose:compose-bom:2025.09.00"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.11.0")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.9.3")
}
