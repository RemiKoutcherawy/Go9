buildscript {
    dependencyLocking {
        lockFile = file("gradle.lockfile")
    }
    configurations.classpath {
        resolutionStrategy.activateDependencyLocking()
    }
}
plugins {
    id("com.android.application") version "9.3.3" apply false
    kotlin("jvm") version "2.0.21" apply false
    kotlin("android") version "2.0.21" apply false
}

// Versions figées dans les gradle.lockfile ; après un changement de dépendance :
// ./gradlew :GoEngine:test :Go9:assembleDebug :Go9:assembleRelease :Go9:lintDebug --write-locks
allprojects {
    dependencyLocking {
        lockAllConfigurations()
    }
}

