plugins {
    id("com.android.application")
}
android {
    namespace = "rk.go9"
    compileSdk = 37
    defaultConfig {
        applicationId = "rk.go9"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"
    }
    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            signingConfig = signingConfigs.getByName("debug")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    lint {
        disable += "IconLauncherShape"
    }
}
dependencies {
    implementation(project(":GoEngine"))
}
