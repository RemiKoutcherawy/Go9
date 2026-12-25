plugins {
    id("com.android.application")
    kotlin("android")
}
android {
    namespace = "rk.go9"
    compileSdk = 35
    buildToolsVersion = "35.0.0"
    defaultConfig {
        applicationId = "RK.Go9"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    lint {
        disable += "IconLauncherShape"
    }
}
dependencies {
    implementation(project(":GoEngine"))
}
