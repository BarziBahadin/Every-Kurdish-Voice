import com.android.build.api.artifact.SingleArtifact

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
}

// sherpa-onnx (speech in and out) ships as an AAR from its GitHub release; it is too big for Git.
// Without it the app still builds: live text and spoken replies show "model missing". See README.
val sherpaAar = file("libs/sherpa-onnx.aar")
val hasSherpa = sherpaAar.exists()

android {
    namespace = "org.everykurdishvoice.app"
    compileSdk = 35

    defaultConfig {
        applicationId = "org.everykurdishvoice.app"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "0.1"
        // Sorani first; Kurmanji strings exist but need a native speaker's review.
        resourceConfigurations += listOf("en", "b+ckb", "b+kmr", "b+sdh", "b+hac")
        ndk { abiFilters += listOf("arm64-v8a") } // physical phones only, no emulator
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    sourceSets["main"].java.srcDir(if (hasSherpa) "src/sherpa/java" else "src/nosherpa/java")

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures {
        compose = true
        buildConfig = true
    }
}

kotlin { jvmToolchain(17) }

dependencies {
    implementation(project(":core"))
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.viewmodel.compose)
    implementation(libs.androidx.lifecycle.runtime.compose)
    implementation(libs.androidx.lifecycle.service)
    implementation(libs.kotlinx.coroutines.android)
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.material3)
    implementation(libs.compose.material.icons)
    implementation(libs.compose.ui.tooling.preview)
    debugImplementation(libs.compose.ui.tooling)
    if (hasSherpa) implementation(files(sherpaAar))
}

// Hard rule: the app never goes online. Fail the build if any library sneaks a network permission in.
androidComponents {
    onVariants { variant ->
        val name = variant.name.replaceFirstChar { it.uppercase() }
        val manifest = variant.artifacts.get(SingleArtifact.MERGED_MANIFEST)
        val check = tasks.register("check${name}NoNetwork") {
            inputs.file(manifest)
            doLast {
                val text = manifest.get().asFile.readText()
                val banned = listOf("android.permission.INTERNET", "android.permission.ACCESS_NETWORK_STATE", "android.permission.ACCESS_WIFI_STATE")
                    .filter { "\"$it\"" in text }
                check(banned.isEmpty()) { "Network permission in the merged manifest: $banned" }
            }
        }
        tasks.matching { it.name == "assemble$name" }.configureEach { dependsOn(check) }
    }
}
