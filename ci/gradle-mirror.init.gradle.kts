// Points every Gradle repository at one internal Maven mirror (Nexus or
// Artifactory) for CI runners without internet access, without changing
// settings.gradle.kts. .gitlab-ci.yml passes it with --init-script.
//
// The mirror must proxy (or contain copies of):
//   Google Maven         https://dl.google.com/dl/android/maven2/
//   Maven Central        https://repo.maven.apache.org/maven2/
//   Gradle Plugin Portal https://plugins.gradle.org/m2/
//
// MAVEN_MIRROR_URL is required; MAVEN_MIRROR_USERNAME and MAVEN_MIRROR_PASSWORD
// only if the mirror needs a login.

val mirrorUrl = System.getenv("MAVEN_MIRROR_URL")
    ?: error("MAVEN_MIRROR_URL is not set. Add it under Settings > CI/CD > Variables.")

fun RepositoryHandler.addMirror() {
    maven {
        name = "internalMirror"
        url = uri(mirrorUrl)
        System.getenv("MAVEN_MIRROR_USERNAME")?.let { user ->
            credentials {
                username = user
                password = System.getenv("MAVEN_MIRROR_PASSWORD")
            }
        }
    }
}

// Settings plugins (the foojay resolver) are resolved while settings.gradle.kts
// runs, before it can be changed, so put the mirror first in line for them.
beforeSettings {
    pluginManagement.repositories.addMirror()
}

// Once settings.gradle.kts has run, drop the public repositories it declared
// (google(), mavenCentral(), gradlePluginPortal()) so nothing tries the internet.
settingsEvaluated {
    pluginManagement.repositories.clear()
    pluginManagement.repositories.addMirror()
    dependencyResolutionManagement.repositories.clear()
    dependencyResolutionManagement.repositories.addMirror()
}
