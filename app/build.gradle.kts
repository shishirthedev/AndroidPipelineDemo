plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

android {
    namespace = "com.example.androidpipelinedemo"
    compileSdk {
        version = release(37)
    }

    defaultConfig {
        applicationId = "com.example.androidpipelinedemo"
        minSdk = 24
        targetSdk = 37
        // CI passes these for releases; local builds fall back to the defaults.
        versionCode = System.getenv("VERSION_CODE")?.toInt() ?: 1
        versionName = System.getenv("VERSION_NAME") ?: "1.0"

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    // Populated by CI from repository secrets. Without them, release builds are unsigned.
    val keystorePath = System.getenv("ANDROID_KEYSTORE_PATH")
    val releaseSigning = keystorePath?.let {
        signingConfigs.create("release") {
            storeFile = file(it)
            storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            keyAlias = System.getenv("ANDROID_KEY_ALIAS")
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
        }
    }

    flavorDimensions += "environment"
    productFlavors {
        create("dev") {
            dimension = "environment"
            applicationIdSuffix = ".dev"
            versionNameSuffix = "-dev"
        }
        create("prod") {
            dimension = "environment"
        }
    }

    buildTypes {
        release {
            optimization {
                enable = false
            }
            signingConfig = releaseSigning
        }
        create("staging") {
            initWith(getByName("release"))
            // A separate package keeps staging from replacing the production app.
            applicationIdSuffix = ".staging"
            // CI adds the staging build number (1.2.0-staging.7); local builds stay "-staging".
            versionNameSuffix = "-staging" +
                (System.getenv("STAGING_BUILD_NUMBER")?.let { ".$it" } ?: "")
            matchingFallbacks += "release"
            // Debug signing keeps local staging builds installable.
            signingConfig = releaseSigning ?: signingConfigs.getByName("debug")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
    buildFeatures {
        compose = true
    }
}

dependencies {
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.compose.ui)
    implementation(libs.androidx.compose.ui.graphics)
    implementation(libs.androidx.compose.ui.tooling.preview)
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    testImplementation(libs.junit)
    androidTestImplementation(platform(libs.androidx.compose.bom))
    androidTestImplementation(libs.androidx.compose.ui.test.junit4)
    androidTestImplementation(libs.androidx.espresso.core)
    androidTestImplementation(libs.androidx.junit)
    debugImplementation(libs.androidx.compose.ui.test.manifest)
    debugImplementation(libs.androidx.compose.ui.tooling)
}