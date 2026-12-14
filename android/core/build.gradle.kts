// Pure Kotlin: no Android here, so every rule runs as a plain JUnit test on any computer.
plugins {
    alias(libs.plugins.kotlin.jvm)
    alias(libs.plugins.kotlin.serialization)
}

kotlin { jvmToolchain(17) }

dependencies {
    implementation(libs.kotlinx.serialization.json)
    testImplementation(kotlin("test"))
    testImplementation(libs.junit.jupiter)
    testImplementation(libs.kotlinx.coroutines.core)
    testRuntimeOnly(libs.junit.platform.launcher)
}

tasks.test {
    useJUnitPlatform()
    // Same fixed zone as the iOS checks (TZ=Asia/Baghdad).
    systemProperty("user.timezone", "Asia/Baghdad")
}
