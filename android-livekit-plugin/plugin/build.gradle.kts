plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.zerosurvivors.livekit"
    compileSdk = 35

    defaultConfig {
        minSdk = 24
        setProperty("archivesBaseName", "ZeroSurvivorsLiveKit")
        manifestPlaceholders["godotPluginName"] = "ZeroSurvivorsLiveKit"
        manifestPlaceholders["godotPluginPackageName"] = "com.zerosurvivors.livekit"
        buildConfigField("String", "GODOT_PLUGIN_NAME", "\"ZeroSurvivorsLiveKit\"")
        consumerProguardFiles("consumer-rules.pro")
    }

    buildFeatures {
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    // Match the game's current Godot 4.3 project version.
    implementation("org.godotengine:godot:4.3.0.stable")
    implementation("io.livekit:livekit-android:2.32.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
}
