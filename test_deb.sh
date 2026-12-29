#!/bin/bash
# Installs a built apptainer .deb in a clean container of its suite (native
# architecture), over the suite's own apptainer where the archive has one,
# then runs it: apptainer --version, the singularity alternative, and, as an
# unprivileged user (user namespaces, no setuid), builds a SIF from a tiny
# busybox root filesystem and runs commands in it. The image is made
# locally: registries rate-limit the CI runners' shared addresses.
#
# The container gets seccomp, AppArmor and the /proc masks lifted so a user
# namespace can mount its own /proc, the way it would on a host. On a host
# that forbids unprivileged user namespaces (Ubuntu 24.04's default AppArmor
# restriction, see the release workflow) the exec step fails.
#
# Usage: ./test_deb.sh <deb> <suite>
set -euo pipefail

DEB=${1:-}
SUITE=${2:-}
if [ -z "$DEB" ] || [ -z "$SUITE" ] || [ ! -f "$DEB" ]; then
    echo "Usage: $0 <deb> <suite>"
    exit 1
fi
case "$SUITE" in
    bookworm|trixie|forky|sid)               IMAGE="debian:${SUITE}" ;;
    jammy|noble|questing|resolute|stonking)  IMAGE="ubuntu:${SUITE}" ;;
    *) echo "❌ Unsupported suite: ${SUITE}"; exit 1 ;;
esac

docker run --rm -i \
    --security-opt seccomp=unconfined \
    --security-opt apparmor=unconfined \
    --security-opt systempaths=unconfined \
    -v "$(realpath "$DEB"):/tmp/$(basename "$DEB"):ro" "$IMAGE" \
    bash -s "/tmp/$(basename "$DEB")" << 'EOS'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
DEB=$1
# Ubuntu ships apptainer and containernetworking-plugins in universe, which
# the minimal images may leave out.
if [ -f /etc/apt/sources.list.d/ubuntu.sources ]; then
    sed -i 's/^Components: main.*/Components: main universe/' /etc/apt/sources.list.d/ubuntu.sources
elif [ -f /etc/apt/sources.list ] && grep -q ubuntu /etc/apt/sources.list \
        && ! grep -qE '^deb .* universe' /etc/apt/sources.list; then
    sed -i 's/ main restricted$/ main restricted universe/' /etc/apt/sources.list
fi
apt-get update -qq
cand=$(apt-cache policy apptainer | awk '/Candidate/{print $2}')
if [ -n "$cand" ] && [ "$cand" != "(none)" ]; then
    apt-get install -y -qq apptainer > /dev/null
    echo "  distro apptainer: $(dpkg-query -W -f='${Version}' apptainer)"
fi
apt-get install -y "$DEB" > /tmp/install.log 2>&1 || { cat /tmp/install.log; exit 1; }
if grep -q 'Configuration file' /tmp/install.log; then
    echo "❌ conffile prompt while upgrading:"; grep -A3 'Configuration file' /tmp/install.log
    exit 1
fi
ours=$(dpkg-query -W -f='${Version}' apptainer)
echo "  installed: $ours"
case "$(basename "$DEB")" in apptainer_${ours}_*) ;; *) echo "❌ $ours is not $(basename "$DEB")"; exit 1 ;; esac
apptainer --version
[ "$(readlink -f /usr/bin/singularity)" = /usr/bin/apptainer ] || { echo "❌ singularity alternative not set"; exit 1; }
singularity --version
grep -q '^cni plugin path = /usr/lib/cni$' /etc/apptainer/apptainer.conf

apt-get install -y -qq busybox-static > /dev/null
# /bin/busybox (Bookworm), /usr/bin/busybox, or /usr/bin/busybox-static
# from Stonking on.
BUSYBOX=$(dpkg -L busybox-static | grep -m1 -E '^(/usr)?/bin/busybox(-static)?$')
useradd -m tester
su tester -s /bin/bash -c 'set -e; cd ~
    mkdir -p rootfs/bin rootfs/etc
    cp '"$BUSYBOX"' rootfs/bin/busybox
    for c in sh cat id; do ln -s busybox rootfs/bin/$c; done
    echo apptainer-smoke-test > rootfs/etc/release
    apptainer -q build test.sif rootfs/
    [ "$(apptainer -s exec test.sif cat /etc/release)" = apptainer-smoke-test ]
    [ "$(apptainer -s exec test.sif id -u)" = "$(id -u)" ]
    apptainer -s exec test.sif sh -c "echo exec ok: uid \$(id -u)"'
EOS
echo "  ✅ $(basename "$DEB") installs and runs on ${SUITE}"
