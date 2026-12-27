plugins {
    id("com.android.application")
}
android {
    namespace = "rk.go9"
    compileSdk = 37
    defaultConfig {
        applicationId = "RK.Go9"
        minSdk = 26
        targetSdk = 35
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
