# syntax=docker/dockerfile:1
# =============================================================================
# OFFLINE ANDROID BUILD IMAGE for CI runners without internet access
# -----------------------------------------------------------------------------
# Everything a build would normally download is baked in here, once, on a
# machine WITH internet:
#   - JDK 17 (base image, for sdkmanager) and JDK 25 (runs Gradle, as pinned
#     in gradle/gradle-daemon-jvm.properties)
#   - Android SDK platform + build-tools        (sdkmanager), licenses accepted
#   - Gradle distribution                       (from gradle-wrapper.properties)
#   - every library the CI tasks need           (AGP, Kotlin, Compose, AndroidX,
#                                                JUnit, Lint) in Gradle's cache
# Builds in the container then run `./gradlew --offline ...` and download nothing.
#
# Build from the repository root. Android's Linux build-tools are x86_64 only,
# so always build for linux/amd64 (also on Apple Silicon Macs):
#   docker build --platform linux/amd64 -f ci/android-build.Dockerfile \
#     -t android-build:jdk17-sdk37 .
#
# Prove it works without internet before using it:
#   git archive HEAD | tar -x -C /tmp/project-copy
#   docker run --rm --network none -v /tmp/project-copy:/project -w /project \
#     android-build:jdk17-sdk37 ./gradlew --offline testDevDebugUnitTest lintDevDebug assembleDevDebug
#
# REBUILD the image whenever dependencies change: gradle/libs.versions.toml,
# the AGP, Kotlin or Gradle version, or compileSdk (update ANDROID_PLATFORM too).
# Code-only changes never need a rebuild.
# =============================================================================

# Ubuntu 22.04 with Eclipse Temurin JDK 17, which AGP 9 requires.
FROM eclipse-temurin:17-jdk-jammy

# Android command-line tools (contains sdkmanager). Latest version:
# https://developer.android.com/studio#command-line-tools-only
ARG CMDLINE_TOOLS_URL=https://dl.google.com/android/repository/commandlinetools-linux-13114758_latest.zip
# Must match compileSdk in app/build.gradle.kts (release(37) -> android-37.0).
ARG ANDROID_PLATFORM="platforms;android-37.0"
# The build-tools version AGP 9.3.3 uses by default.
ARG ANDROID_BUILD_TOOLS="build-tools;36.0.0"

# Where the SDK lives; AGP finds it through ANDROID_HOME.
ENV ANDROID_HOME=/opt/android-sdk
# Where Gradle keeps its distribution and dependency cache. A fixed path, so
# builds in the container find everything baked in below.
ENV GRADLE_USER_HOME=/opt/gradle-home
# Put sdkmanager on the PATH.
ENV PATH=$PATH:$ANDROID_HOME/cmdline-tools/latest/bin

# unzip/curl to install the SDK; git for any build step that calls it.
RUN apt-get update \
 && apt-get install -y --no-install-recommends unzip curl git \
 && rm -rf /var/lib/apt/lists/*

# The zip contains a "cmdline-tools" folder; sdkmanager expects it at
# $ANDROID_HOME/cmdline-tools/latest. On a flaky connection, curl retries any
# error and resumes the partial download (-C -) instead of starting over.
RUN mkdir -p "$ANDROID_HOME/cmdline-tools" \
 && curl -fsSL --retry 10 --retry-all-errors --retry-delay 5 -C - \
      "$CMDLINE_TOOLS_URL" -o /tmp/cmdline-tools.zip \
 && unzip -q /tmp/cmdline-tools.zip -d /tmp \
 && mv /tmp/cmdline-tools "$ANDROID_HOME/cmdline-tools/latest" \
 && rm /tmp/cmdline-tools.zip

# Accept the SDK licenses (AGP refuses to build without them), then install
# the exact platform and build-tools the project uses. Both download Google's
# package list, so they get up to 3 attempts in case the connection drops;
# the step fails if all of them fail.
RUN for attempt in 1 2 3; do \
      (yes | sdkmanager --licenses) \
        && sdkmanager "$ANDROID_PLATFORM" "$ANDROID_BUILD_TOOLS" && break; \
      [ "$attempt" = 3 ] && exit 1; sleep 15; \
    done

# The project pins the JVM that runs Gradle to Java 25
# (gradle/gradle-daemon-jvm.properties: toolchainVersion=25). Bring JDK 25 in
# from the official image and make it the default, so Gradle never needs to
# download a JDK.
COPY --from=eclipse-temurin:25-jdk-noble /opt/java/openjdk /opt/jdk-25
ENV JAVA_HOME=/opt/jdk-25
ENV PATH=/opt/jdk-25/bin:$PATH
# Tell Gradle where the JDKs are, and never to download one: offline, a missing
# JDK should fail immediately instead of hanging on a download.
RUN mkdir -p "$GRADLE_USER_HOME" \
 && printf '%s\n' \
      'org.gradle.java.installations.paths=/opt/jdk-25,/opt/java/openjdk' \
      'org.gradle.java.installations.auto-download=false' \
      > "$GRADLE_USER_HOME/gradle.properties"

# Download Gradle and every dependency by running the CI tasks once on a
# temporary copy of the project. The project is bind-mounted, not COPY'd, so
# no source code ends up in the image; only Gradle's caches stay behind.
# .dockerignore keeps local.properties, build outputs and keystores out.
# Up to 3 attempts: a retry keeps what was already downloaded.
RUN --mount=type=bind,target=/src \
    cp -r /src /tmp/project \
 && cd /tmp/project \
 && for attempt in 1 2 3; do \
      ./gradlew --no-daemon testDevDebugUnitTest lintDevDebug assembleDevDebug && break; \
      [ "$attempt" = 3 ] && exit 1; sleep 15; \
    done \
 && cd / \
 && rm -rf /tmp/project "$GRADLE_USER_HOME/daemon"
