// Root build file. Versions are pinned; plugins are applied in app/build.gradle.kts.
plugins {
    id("com.android.application") version "8.5.2" apply false
    id("org.jetbrains.kotlin.android") version "1.9.24" apply false
    id("kotlin-kapt") version "1.9.24" apply false
    id("com.google.dagger.hilt.android") version "2.51" apply false
}
