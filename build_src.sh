#!/bin/bash
# Creates one source package per suite (apptainer_<ver>-<build>~<suite>.dsc
# and .debian.tar.xz), all sharing one apptainer_<ver>.orig.tar.gz, upstream's
# release tarball (it vendors the Go modules). build_debian.sh compiles each
# suite's .deb from its own .dsc.
#
# Each suite gets its own build: the starter links the suite's libseccomp
# and glibc, and the Ubuntu suites that restrict unprivileged user namespaces
# (noble and later) also get the AppArmor userns profile, as Ubuntu's own
# apptainer does. The source packages only differ in debian/changelog.
#
# Usage: ./build_src.sh <apptainer_version> <build_version> [suite...]
set -euo pipefail

apptainer_VERSION=${1:-}
BUILD_VERSION=${2:-}
if [ -z "$apptainer_VERSION" ] || [ -z "$BUILD_VERSION" ]; then
    echo "Usage: $0 <apptainer_version> <build_version> [suite...]"
    echo "Example: $0 1.6.1 1"
    exit 1
fi
shift 2

SUITES=("$@")
[ ${#SUITES[@]} -gt 0 ] || SUITES=(bookworm trixie forky sid jammy noble questing resolute stonking)

PACKAGE_NAME="apptainer"
UPSTREAM_REPO="apptainer/apptainer"
ORIG_TARBALL="${PACKAGE_NAME}_${apptainer_VERSION}.orig.tar.gz"
BUILD_DIR="${PACKAGE_NAME}-${apptainer_VERSION}"

# A rebuild of an upstream version already released here (a +N build bump)
# must ship the very same orig tarball: the pool holds one per upstream
# version and reprepro refuses a different one. Reuse the earlier release's copy.
if [ ! -f "$ORIG_TARBALL" ]; then
    for ((b = BUILD_VERSION - 1; b >= 1; b--)); do
        if wget -q "https://github.com/dariogriffo/apptainer-debian/releases/download/${apptainer_VERSION}%2B${b}/${ORIG_TARBALL}" -O "$ORIG_TARBALL"; then
            echo "  Reusing $ORIG_TARBALL from release ${apptainer_VERSION}+${b}"
            break
        fi
        rm -f "$ORIG_TARBALL"
    done
fi

# Upstream's release asset apptainer-<ver>.tar.gz (not GitHub's tag archive):
# it carries vendor/ and the VERSION file. Checked against the sha256 digest
# GitHub records for the asset.
if [ ! -f "$ORIG_TARBALL" ]; then
    ASSET="apptainer-${apptainer_VERSION}.tar.gz"
    echo "Downloading ${ASSET} from upstream's v${apptainer_VERSION} release..."
    wget -q "https://github.com/${UPSTREAM_REPO}/releases/download/v${apptainer_VERSION}/${ASSET}" -O "$ORIG_TARBALL"
    auth=()
    [ -n "${GITHUB_TOKEN:-}" ] && auth=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
    digest=$(curl -fsSL "${auth[@]}" "https://api.github.com/repos/${UPSTREAM_REPO}/releases/tags/v${apptainer_VERSION}" \
        | jq -r --arg n "$ASSET" '.assets[] | select(.name == $n) | .digest // empty')
    case "$digest" in
        sha256:*) echo "${digest#sha256:}  ${ORIG_TARBALL}" | sha256sum -c - ;;
        *) echo "❌ No sha256 digest published for ${ASSET}"; rm -f "$ORIG_TARBALL"; exit 1 ;;
    esac
else
    echo "  Using existing $ORIG_TARBALL"
fi

build_source_package() {
    local suite=$1
    local FULL_VERSION="${apptainer_VERSION}-${BUILD_VERSION}~${suite}"

    echo "  Building source package ${FULL_VERSION}..."

    rm -rf "$BUILD_DIR"
    tar -xf "$ORIG_TARBALL"
    if [ ! -d "$BUILD_DIR/vendor" ] || [ "$(cat "$BUILD_DIR/VERSION" 2>/dev/null)" != "${apptainer_VERSION}" ]; then
        echo "❌ Unexpected upstream source: no vendor/, or VERSION is not ${apptainer_VERSION}"
        exit 1
    fi

    # Upstream's own packaging lives in dist/debian; ours goes in debian/.
    rm -rf "$BUILD_DIR/debian"
    cp -r debian "$BUILD_DIR/"

    cat > "$BUILD_DIR/debian/changelog" << EOF2
apptainer (${FULL_VERSION}) ${suite}; urgency=medium

  * New upstream release ${apptainer_VERSION}, built for ${suite}.

 -- Dario Griffo <dariogriffo@gmail.com>  $(date -R)
EOF2

    dpkg-source -b "$BUILD_DIR"
    rm -rf "$BUILD_DIR"
}

for suite in "${SUITES[@]}"; do
    build_source_package "$suite"
done

echo ""
ls -la "${PACKAGE_NAME}_"*.dsc "${PACKAGE_NAME}_"*.orig.tar.gz "${PACKAGE_NAME}_"*.debian.tar.xz
