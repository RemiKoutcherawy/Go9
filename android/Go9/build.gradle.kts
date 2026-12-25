plugins {
    id("com.android.application")
    kotlin("android")
}
android {
    namespace = "RK.Go9"
    compileSdk = 35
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
}
dependencies {
    implementation(project(":GoEngine"))
}
