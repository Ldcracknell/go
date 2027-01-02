import org.gradle.api.DefaultTask
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.file.FileSystemOperations
import org.gradle.api.tasks.InputDirectory
import org.gradle.api.tasks.OutputDirectory
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction
import javax.inject.Inject

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "local.liams.go.beginner"
    compileSdk {
        version = release(37) { minorApiLevel = 1 }
    }
    ndkVersion = "28.2.13676358"

    defaultConfig {
        applicationId = "local.liams.go.beginner"
        minSdk = 26
        targetSdk = 37
        versionCode = 1
        versionName = "1.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"

        ndk {
            // KataGo is only practical on 64-bit CPUs. x86_64 is for emulators and Chromebooks.
            abiFilters += listOf("arm64-v8a", "x86_64")
        }
        externalNativeBuild {
            cmake {
                targets += "gobeginner"
            }
        }
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
            version = "3.31.6"
        }
    }

    // Updates only install over a build signed with the same key, so releases need a fixed one.
    val releaseKeystore = providers.environmentVariable("ANDROID_KEYSTORE").orNull?.takeIf { it.isNotEmpty() }
    if (releaseKeystore != null) {
        val releasePassword = providers.environmentVariable("ANDROID_KEYSTORE_PASSWORD").orNull
            ?.takeIf { it.isNotEmpty() }
            ?: error("ANDROID_KEYSTORE_PASSWORD must be set when ANDROID_KEYSTORE is set.")
        signingConfigs.create("release") {
            storeFile = rootProject.file(releaseKeystore)
            storePassword = releasePassword
            keyAlias = "go"
            keyPassword = releasePassword
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            // Without the release key, use the local debug key so the APK can still be sideloaded.
            signingConfig = signingConfigs.getByName(if (releaseKeystore != null) "release" else "debug")
        }
    }

    buildFeatures {
        compose = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    androidResources {
        // Already gzipped. Storing them as-is also lets ModelStore read their exact size.
        noCompress += "model"
    }
}

/**
 * Shares the KataGo networks with the iOS app instead of committing them twice.
 * The extra ".model" suffix stops the asset pipeline from unzipping ".gz" files.
 */
abstract class CopyModels @Inject constructor(private val fs: FileSystemOperations) : DefaultTask() {
    @get:InputDirectory
    @get:PathSensitive(PathSensitivity.RELATIVE)
    abstract val source: DirectoryProperty

    @get:OutputDirectory
    abstract val output: DirectoryProperty

    @TaskAction
    fun copy() {
        fs.sync {
            from(source) {
                include("*.gz")
                rename { "$it.model" }
            }
            into(output)
        }
    }
}

val copyModels = tasks.register<CopyModels>("copyModels") {
    source = rootProject.layout.projectDirectory.dir("../GoBeginner/Resources")
}

androidComponents {
    onVariants { variant ->
        variant.sources.assets?.addGeneratedSourceDirectory(copyModels, CopyModels::output)
    }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2026.12.00"))
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.core:core-ktx:1.20.0")
    implementation("androidx.activity:activity-compose:1.13.1")

    testImplementation("junit:junit:4.13.2")
    androidTestImplementation("androidx.test.ext:junit:1.3.0")
    androidTestImplementation("androidx.test:runner:1.7.0")
}
