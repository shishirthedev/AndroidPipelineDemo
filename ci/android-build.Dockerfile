# =============================================================================
# ANDROID BUILD IMAGE for GitLab CI runners without internet access
# -----------------------------------------------------------------------------
# Contains everything a build needs that would normally be downloaded:
#   JDK 17, Android SDK (platform + build-tools) with licenses accepted, and the
#   Gradle distribution from gradle/wrapper/gradle-wrapper.properties.
# Dependencies (AGP, AndroidX, Kotlin...) still come from your internal Maven
# mirror at build time; see ci/gradle-mirror.init.gradle.kts.
#
# Build it where the internet (or an internal mirror of these URLs) is
# reachable, from the repository root, then push it to the internal registry:
#   docker build -f ci/android-build.Dockerfile -t registry.internal/android-build:jdk17-sdk37 .
#   docker push registry.internal/android-build:jdk17-sdk37
#
# Rebuild it when compileSdk, the AGP version or the Gradle wrapper version
# changes, otherwise the offline build will try to download what is missing.
# =============================================================================

# Ubuntu 22.04 with Eclipse Temurin JDK 17, which AGP 9 requires.
FROM eclipse-temurin:17-jdk-jammy

# Android command-line tools (contains sdkmanager). Point it at an internal
# copy if dl.google.com is not reachable. Latest version:
# https://developer.android.com/studio#command-line-tools-only
ARG CMDLINE_TOOLS_URL=https://dl.google.com/android/repository/commandlinetools-linux-13114758_latest.zip
# Must match compileSdk in app/build.gradle.kts (release(37) -> android-37.0).
ARG ANDROID_PLATFORM="platforms;android-37.0"
# The build-tools version AGP 9.3.3 uses by default.
ARG ANDROID_BUILD_TOOLS="build-tools;36.0.0"

# Where the SDK lives; AGP finds it through ANDROID_HOME.
ENV ANDROID_HOME=/opt/android-sdk
# Put sdkmanager on the PATH.
ENV PATH=$PATH:$ANDROID_HOME/cmdline-tools/latest/bin

# unzip/curl to install the SDK; git for any build step that calls it.
RUN apt-get update \
 && apt-get install -y --no-install-recommends unzip curl git \
 && rm -rf /var/lib/apt/lists/*

# The zip contains a "cmdline-tools" folder; sdkmanager expects it at
# $ANDROID_HOME/cmdline-tools/latest.
RUN mkdir -p "$ANDROID_HOME/cmdline-tools" \
 && curl -fsSL "$CMDLINE_TOOLS_URL" -o /tmp/cmdline-tools.zip \
 && unzip -q /tmp/cmdline-tools.zip -d /tmp \
 && mv /tmp/cmdline-tools "$ANDROID_HOME/cmdline-tools/latest" \
 && rm /tmp/cmdline-tools.zip

# Accept the SDK licenses (AGP refuses to build without them), then install
# the exact platform and build-tools the project uses.
RUN yes | sdkmanager --licenses > /dev/null \
 && sdkmanager "$ANDROID_PLATFORM" "$ANDROID_BUILD_TOOLS"

# Bake the Gradle distribution into the image: run the project's wrapper once
# so it downloads the version pinned in gradle-wrapper.properties into
# /opt/gradle-home. .gitlab-ci.yml copies it into the job's Gradle home.
COPY gradlew /tmp/gradle-wrapper/gradlew
COPY gradle/wrapper /tmp/gradle-wrapper/gradle/wrapper
RUN cd /tmp/gradle-wrapper \
 && GRADLE_USER_HOME=/opt/gradle-home ./gradlew --version \
 && rm -rf /tmp/gradle-wrapper /opt/gradle-home/daemon /opt/gradle-home/native
