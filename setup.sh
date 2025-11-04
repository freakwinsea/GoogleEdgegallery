#!/bin/sh
# POSIX-safe Android SDK bootstrap for Jules runners
# Writes logs to setup.log and a success marker setup.ok

set -eu  # no pipefail in POSIX sh
# comment out the next line if the runner is chatty enough already
set -x

# -------- config (env-overridable) --------
: "${ANDROID_API_LEVEL:=34}"
: "${ANDROID_BUILD_TOOLS:=34.0.0}"
: "${CMDLINE_TOOLS_VERSION:=11076708}"
: "${ANDROID_SDK_ROOT:=$PWD/.android-sdk}"   # keep it inside the repo workspace
: "${JAVA_FALLBACK:=true}"

ANDROID_HOME="$ANDROID_SDK_ROOT"
PATH="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools:$PATH"
export ANDROID_SDK_ROOT ANDROID_HOME PATH

LOGFILE="$PWD/setup.log"
exec > >(tee -a "$LOGFILE") 2>&1

log() { printf '\n[%s] %s\n' "$(date -u +%H:%M:%S)" "$*"; }
cleanup() {
  status=$?
  if [ $status -ne 0 ]; then
    echo "[FAIL] Setup exited with status $status. See $LOGFILE"
  else
    echo "[OK] Setup completed."
    echo "OK $(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$PWD/setup.ok"
  fi
}
trap cleanup EXIT HUP INT TERM

have() { command -v "$1" >/dev/null 2>&1; }
ensure_dir() { mkdir -p "$1"; }
dl() {
  # dl <url> <dest>
  url="$1"; dest="$2"
  if have curl; then
    curl -fL --retry 3 --retry-delay 2 -o "$dest" "$url"
  elif have wget; then
    wget -q -O "$dest" "$url"
  else
    echo "No curl or wget available for $url" >&2
    return 1
  fi
}

# -------- ensure Java (pkg if possible, else portable JDK) --------
ensure_java() {
  if have java; then java -version || true; return 0; fi

  # best effort package installs (ignored if blocked)
  if have apt-get; then
    (apt-get update -y && apt-get install -y --no-install-recommends ca-certificates curl wget unzip openjdk-17-jdk) || true
  elif have apk; then
    (apk add --no-cache ca-certificates curl wget unzip openjdk17) || true
  elif have dnf; then
    (dnf install -y java-17-openjdk wget unzip ca-certificates) || true
  fi
  if have java; then java -version || true; return 0; fi

  [ "$JAVA_FALLBACK" = "true" ] || { echo "Java missing and fallback disabled"; return 1; }

  # portable Temurin JDK based on arch
  ARCH="$(uname -m)"
  JDKDIR="$HOME/.jdk"
  ensure_dir "$JDKDIR"
  case "$ARCH" in
    x86_64|amd64)
      JURL="https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.11+9/OpenJDK17U-jdk_x64_linux_hotspot_17.0.11_9.tar.gz"
      ;;
    aarch64|arm64)
      JURL="https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.11+9/OpenJDK17U-jdk_aarch64_linux_hotspot_17.0.11_9.tar.gz"
      ;;
    *)
      echo "Unsupported arch for portable JDK: $ARCH"; return 1
      ;;
  esac
  TMP="$JDKDIR/jdk17.tgz"
  log "Downloading portable JDK for $ARCH..."
  dl "$JURL" "$TMP"
  tar -xzf "$TMP" -C "$JDKDIR" --strip-components=1
  rm -f "$TMP"
  export JAVA_HOME="$JDKDIR"
  PATH="$JAVA_HOME/bin:$PATH"
  export PATH
  java -version
}

# -------- install cmdline-tools (sdkmanager) --------
install_cmdline_tools() {
  ensure_dir "$ANDROID_SDK_ROOT/cmdline-tools"
  SDKM="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin/sdkmanager"
  if [ -x "$SDKM" ]; then return 0; fi

  TMPZIP="$(mktemp 2>/dev/null || echo "$PWD/ctools.zip")"
  URL_VER="https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS_VERSION}_latest.zip"
  URL_LATEST="https://dl.google.com/android/repository/commandlinetools-linux-latest.zip"

  log "Downloading Android commandline-tools..."
  if ! dl "$URL_VER" "$TMPZIP"; then
    log "Versioned URL failed; trying unversioned latest..."
    dl "$URL_LATEST" "$TMPZIP"
  fi

  BYTES=$(wc -c <"$TMPZIP" | tr -d ' ')
  [ "$BYTES" -gt 1000000 ] || { echo "Downloaded ZIP too small: $BYTES bytes"; return 1; }

  # unzip may be missing; fall back to jar from JDK
  if have unzip; then
    unzip -q "$TMPZIP" -d "$ANDROID_SDK_ROOT/cmdline-tools"
  else
    "$JAVA_HOME/bin/jar" xf "$TMPZIP"
    if [ -d cmdline-tools ]; then
      ensure_dir "$ANDROID_SDK_ROOT/cmdline-tools"
      mv cmdline-tools "$ANDROID_SDK_ROOT/cmdline-tools/"
    fi
  fi
  rm -f "$TMPZIP"

  # normalize to .../latest
  if [ -d "$ANDROID_SDK_ROOT/cmdline-tools/cmdline-tools" ]; then
    mv "$ANDROID_SDK_ROOT/cmdline-tools/cmdline-tools" "$ANDROID_SDK_ROOT/cmdline-tools/latest"
  elif [ -d "$ANDROID_SDK_ROOT/cmdline-tools/tools" ]; then
    mv "$ANDROID_SDK_ROOT/cmdline-tools/tools" "$ANDROID_SDK_ROOT/cmdline-tools/latest"
  fi

  [ -x "$SDKM" ] || { echo "sdkmanager not found after install"; return 1; }
  PATH="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$PATH"
  export PATH
  sdkmanager --version
}

# -------- core SDK packages --------
install_core_sdk() {
  yes | sdkmanager --sdk_root="$ANDROID_SDK_ROOT" \
    "platform-tools" \
    "platforms;android-${ANDROID_API_LEVEL}" \
    "build-tools;${ANDROID_BUILD_TOOLS}"
  yes | sdkmanager --sdk_root="$ANDROID_SDK_ROOT" --licenses >/dev/null || true
}

# -------- run steps --------
log "Ensuring Java..."
ensure_java

log "Installing Android commandline-tools..."
install_cmdline_tools

log "Installing core SDK packages..."
install_core_sdk

log "Validation:"
echo "JAVA:"; java -version
echo "SDKMANAGER:"; sdkmanager --version
echo "ADB:"; "$ANDROID_SDK_ROOT/platform-tools/adb" version || true

echo "ANDROID_SDK_ROOT=$ANDROID_SDK_ROOT"
ls -l "$ANDROID_SDK_ROOT" || true
