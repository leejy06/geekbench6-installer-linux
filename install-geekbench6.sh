#!/usr/bin/env bash
#
# Geekbench 6 installer for Ubuntu/Debian on x86_64.
# Downloads archives from the official Primate Labs CDN.

set -Eeuo pipefail
umask 022

DEFAULT_VERSION="6.7.1"
INSTALL_ROOT="/opt/geekbench6"
COMMAND_PATH="/usr/local/bin/geekbench6"
TEMP_DIR=""
WRAPPER_TEMP=""

# SHA-256 checksums for the official Linux x86_64 archives.
declare -Ar RELEASE_CHECKSUMS=(
    ["6.7.2"]="fe274fe6118db6db068b9c98f6495c91f00602bdc23fae70ee4cb890ae7c714c"
    ["6.7.1"]="0ddca977deb6d9db4bd866485f9408e72e2869d0dea0737b18d4bfe472858ace"
    ["6.7.0"]="4a7b77d7bf517bfcf0c68a75a6fcd6177f535d78bc65406535607ebfbf98137f"
    ["6.6.0"]="c94510f3658cd31d55bbc5feb21aef19f5a34ff4036f789643c0dc212104b0e7"
    ["6.5.0"]="c7156003f3fe7aedc986af7b02fbf654de8ab5e9ff530cab17c088ad3c2b0538"
)

die() {
    printf '[ERROR] %s\n' "$*" >&2
    exit 1
}

cleanup() {
    if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
        rm -rf -- "$TEMP_DIR"
    fi
    if [[ -n "$WRAPPER_TEMP" ]]; then
        rm -f -- "$WRAPPER_TEMP"
    fi
}

check_installation() {
    local directory="$1"
    [[ -f "$directory/geekbench6" && -x "$directory/geekbench6" ]] ||
        die "The Geekbench launcher is missing or not executable in $directory."
    [[ -f "$directory/geekbench.plar" && -f "$directory/geekbench-workload.plar" ]] ||
        die "Geekbench data files are missing in $directory."
}

trap cleanup EXIT

(( $# <= 1 )) || die "Pass one version or run sudo bash install-geekbench6.sh to choose."

if [[ "$EUID" -ne 0 ]]; then
    die "Run this installer with sudo bash install-geekbench6.sh."
fi

ARCHITECTURE="$(uname -m)"
[[ "$ARCHITECTURE" == "x86_64" ]] ||
    die "This installer requires x86_64. Detected $ARCHITECTURE."

command -v apt-get >/dev/null 2>&1 ||
    die "This installer supports Ubuntu and Debian systems using apt."

if (( $# == 1 )); then
    VERSION="$1"
else
    printf '\nGeekbench 6 releases with built-in checksums\n'
    printf '  %s\n' "${!RELEASE_CHECKSUMS[@]}" | sort -Vr
    printf '\nNew installs of unlisted releases require a trusted SHA-256 checksum.\n'
    printf 'Enter a version or press Enter for %s. ' "$DEFAULT_VERSION"
    read -r VERSION || die "No version was selected."
    VERSION="${VERSION:-$DEFAULT_VERSION}"
fi

[[ "$VERSION" =~ ^6\.[0-9]+\.[0-9]+$ ]] ||
    die "Enter a Geekbench 6 version such as 6.7.1."

SOURCE_DIR="Geekbench-${VERSION}-Linux"
ARCHIVE="${SOURCE_DIR}.tar.gz"
DOWNLOAD_URL="https://cdn.geekbench.com/${ARCHIVE}"
INSTALL_DIR="$INSTALL_ROOT/$VERSION"

printf '\nGeekbench 6 installer\n'
printf 'Version   %s\n' "$VERSION"
printf 'Source    %s\n' "$DOWNLOAD_URL"
printf 'Install   %s\n\n' "$INSTALL_DIR"
printf 'After confirmation, geekbench6 will point to this version.\n'
printf 'A CPU benchmark can use all cores and cause player lag.\n'
printf 'Run it during maintenance or with customer game servers stopped.\n\n'

if command -v docker >/dev/null 2>&1; then
    RUNNING_CONTAINERS="$(docker ps --format '  {{.Names}}  {{.Status}}' 2>/dev/null || true)"
    if [[ -n "$RUNNING_CONTAINERS" ]]; then
        printf '[WARN] Docker containers are running.\n%s\n\n' "$RUNNING_CONTAINERS"
    fi
fi

printf 'Continue with Geekbench %s? [y/N] ' "$VERSION"
if ! read -r ANSWER || [[ ! "${ANSWER,,}" =~ ^(y|yes)$ ]]; then
    printf 'Cancelled.\n'
    exit 0
fi

if [[ -e "$INSTALL_DIR" || -L "$INSTALL_DIR" ]]; then
    printf '[INFO] Using the existing installation at %s.\n' "$INSTALL_DIR"
else
    EXPECTED_SHA256="${RELEASE_CHECKSUMS[$VERSION]:-}"
    if [[ -z "$EXPECTED_SHA256" ]]; then
        printf 'Enter a trusted SHA-256 for %s. ' "$ARCHIVE"
        read -r EXPECTED_SHA256 || die "A SHA-256 checksum is required for $VERSION."
        [[ "$EXPECTED_SHA256" =~ ^[0-9a-fA-F]{64}$ ]] ||
            die "A SHA-256 checksum must contain exactly 64 hexadecimal characters."
        EXPECTED_SHA256="${EXPECTED_SHA256,,}"
    fi

    printf '\n[INFO] Installing download requirements\n'
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y ca-certificates curl tar zlib1g libgcc-s1

    # Stage on the same filesystem so the final directory can be renamed into place.
    mkdir -p -- "$INSTALL_ROOT"
    TEMP_DIR="$(mktemp -d -- "$INSTALL_ROOT/.install.XXXXXX")"

    printf '[INFO] Downloading Geekbench %s from Primate Labs\n' "$VERSION"
    curl --disable \
        --fail \
        --location \
        --proto '=https' \
        --proto-redir '=https' \
        --tlsv1.2 \
        --retry 3 \
        --retry-delay 2 \
        --output "$TEMP_DIR/$ARCHIVE" \
        "$DOWNLOAD_URL" ||
        die "Could not download Geekbench $VERSION from $DOWNLOAD_URL."

    printf '[INFO] Verifying SHA-256 checksum\n'
    printf '%s  %s\n' "$EXPECTED_SHA256" "$TEMP_DIR/$ARCHIVE" |
        sha256sum --check --status ||
        die "Checksum verification failed for Geekbench $VERSION."

    printf '[INFO] Validating archive structure\n'
    tar -tzf "$TEMP_DIR/$ARCHIVE" > "$TEMP_DIR/archive-list.txt"
    if grep -Eq '(^/|(^|/)\.\.(/|$))' "$TEMP_DIR/archive-list.txt"; then
        die "The downloaded archive contains an unsafe path."
    fi
    grep -Fxq -e "$SOURCE_DIR/geekbench6" -e "./$SOURCE_DIR/geekbench6" "$TEMP_DIR/archive-list.txt" ||
        die "The Geekbench launcher was not found under $SOURCE_DIR in the archive."

    mkdir -- "$TEMP_DIR/extracted"
    tar -xzf "$TEMP_DIR/$ARCHIVE" -C "$TEMP_DIR/extracted" --no-same-owner --no-same-permissions
    STAGED_DIR="$TEMP_DIR/extracted/$SOURCE_DIR"
    check_installation "$STAGED_DIR"

    mv -nT -- "$STAGED_DIR" "$INSTALL_DIR" ||
        [[ -d "$INSTALL_DIR" ]] ||
        die "Could not install Geekbench in $INSTALL_DIR."
fi

check_installation "$INSTALL_DIR"

# Publish the command after checking the selected installation.
mkdir -p -- "${COMMAND_PATH%/*}"
WRAPPER_TEMP="$(mktemp -- "${COMMAND_PATH}.XXXXXX")"
printf '%s\n' \
    '#!/usr/bin/env bash' \
    "cd -- \"$INSTALL_DIR\" || exit 1" \
    "exec \"$INSTALL_DIR/geekbench6\" \"\$@\"" > "$WRAPPER_TEMP"
chmod 0755 -- "$WRAPPER_TEMP"
mv -fT -- "$WRAPPER_TEMP" "$COMMAND_PATH"
WRAPPER_TEMP=""

printf '\n[OK] %s now runs Geekbench %s.\n\n' "$COMMAND_PATH" "$VERSION"
printf 'Run the full CPU benchmark now? [y/N] '
if read -r RUN_ANSWER && [[ "${RUN_ANSWER,,}" =~ ^(y|yes)$ ]]; then
    printf '\nStarting Geekbench. Wait for it to finish before starting game servers.\n\n'
    cd -- "$INSTALL_DIR"
    cleanup
    trap - EXIT
    exec "$INSTALL_DIR/geekbench6" --cpu
fi

printf '\nTo run the CPU benchmark later, use geekbench6 --cpu.\n'
