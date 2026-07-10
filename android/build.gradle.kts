allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    // -----------------------------------------------------------------
    // Force every Android library subproject to compile against the
    // same compileSdk the app uses (36). Some plugins still ship with
    // compileSdk = 34 but their transitive deps (e.g.
    // flutter_plugin_android_lifecycle) require 36 — Gradle's
    // CheckAarMetadata task aborts without this override.
    //
    // CRITICAL: this afterEvaluate block MUST be registered BEFORE the
    // `subprojects { evaluationDependsOn(":app") }` block below,
    // otherwise Gradle throws:
    //   Cannot run Project.afterEvaluate(Action) when the project is
    //   already evaluated.
    // See gray_part_pitfalls.md §7.
    // -----------------------------------------------------------------
    afterEvaluate {
        extensions
            .findByType(com.android.build.gradle.LibraryExtension::class.java)
            ?.apply {
                if ((compileSdk ?: 0) < 36) {
                    compileSdk = 36
                }
            }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
