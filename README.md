![GitHub Downloads (all assets, all releases)](https://img.shields.io/github/downloads/dariogriffo/apptainer-debian/total)
![GitHub Downloads (all assets, latest release)](https://img.shields.io/github/downloads/dariogriffo/apptainer-debian/latest/total)
![GitHub Release](https://img.shields.io/github/v/release/dariogriffo/apptainer-debian)
![GitHub Release Date](https://img.shields.io/github/release-date/dariogriffo/apptainer-debian)

<h1>
   <p align="center">
     <a href="https://www.debian.org/"><img src="https://github.com/dariogriffo/apptainer-debian/blob/main/debian-logo.png" alt="Debian Logo" width="104"></a>
     <br>Apptainer for Debian
   </p>
</h1>
<p align="center">
 Container platform for HPC and scientific computing, the successor of Singularity.
</p>

# Apptainer for Debian

This repository contains build scripts to produce the _unofficial_ Debian and
Ubuntu packages (.deb) for [Apptainer](https://apptainer.org/)
hosted at [deb.griffo.io](https://deb.griffo.io)

Apptainer runs containers as the user who starts them, with no daemon, from
single-file SIF images or from OCI images (`docker://`, `oras://`), and is
built for HPC clusters and scientific workloads. It is the successor of
Singularity: `singularity` and `run-singularity` still work.

The package is `apptainer` and so is the command.

**Why this package.** Debian ships apptainer only in Sid (1.4.5) and Ubuntu
only from Questing on (1.4.0 to 1.4.5); Bookworm, Trixie, Forky, Jammy and
Noble have none. This repository builds the latest release for every
supported suite. The version (`1.6.1-1~<suite>`) sorts above the
distribution's own apptainer, so `apt upgrade` replaces it.

**Same layout as Debian's package.** Packaging follows Debian's own apptainer
(`sources.debian.org/src/apptainer`): one `apptainer` package, Section admin,
`Provides: singularity-container`, depending on `ca-certificates`,
`containernetworking-plugins`, `squashfs-tools` and `uidmap`, with the same
files: `/usr/bin/apptainer`, the helpers in `/usr/lib/<multiarch>/apptainer`,
the configuration in `/etc/apptainer` (conffiles), man pages, bash completion,
examples, and `singularity` / `run-singularity` through the `singularity`
alternative.

- **No setuid starter.** Like Debian (built `--without-suid`), Apptainer runs
  in unprivileged mode with user namespaces; there is no `starter-suid` and no
  `apptainer-suid` package.
- **CNI plugins from `containernetworking-plugins`** (`/usr/lib/cni`), set as
  `cni plugin path` in `/etc/apptainer/apptainer.conf`, instead of a bundled
  copy (`--without-network`).
- **No bundled FUSE helpers.** Upstream's own packages carry squashfuse,
  fuse2fs, fuse-overlayfs and gocryptfs; Debian's doesn't, and neither does
  this one. Without `squashfuse`, a SIF is unpacked into a temporary sandbox
  each time it runs (`INFO: Converting SIF file to temporary sandbox...`).
  Install `squashfuse` (and `fuse2fs` for ext3 overlays) from your
  distribution to mount images in place.
- **Ubuntu 24.04 and later** restrict unprivileged user namespaces with
  AppArmor. As Ubuntu's own apptainer does, the Noble, Questing, Resolute and
  Stonking builds install an AppArmor profile (`/etc/apparmor.d/apptainer`)
  that allows them for `apptainer` and its starter.
- Ubuntu's `singularity-container` (SingularityCE, Noble to Resolute) ships
  the same `singularity` man pages, so the two can't be installed together:
  installing apptainer removes it, as upstream's own package does.

**Coming from upstream's `.deb` or its PPA.** Upstream's packages install
`apptainer` plus the optional setuid `apptainer-suid`, which requires the
exact same `apptainer` version. To switch to this package, remove
`apptainer-suid` with it: `sudo apt install apptainer` (or
`apt full-upgrade`) proposes that removal; a plain `apt upgrade` keeps both
back instead. Upstream's packages keep their helpers in `/usr/libexec/apptainer`;
this one uses Debian's paths.

**Network use.** Apptainer has no update check or telemetry. It talks to the
network only for what you ask: pulling and pushing images (`docker://` from
Docker Hub by default, `oras://`, `library://` through the configured remote,
`cloud.apptainer.org` in `/etc/apptainer/remote.yaml`), and the PGP keyserver
(`https://keys.openpgp.org` by default) for `apptainer key search/pull/push`
and when verifying signed images.

Currently supported distros are:
- Debian Bookworm (v12), Trixie (v13), Forky (v14), Sid
- Ubuntu Jammy (22.04), Noble (24.04), Questing (25.10), Resolute (26.04), Stonking (26.10)

Each suite gets its own build: the starter links the suite's own glibc and
libseccomp, and the Ubuntu builds from Noble on carry the AppArmor profile.
It is compiled from upstream's release tarball, with its vendored Go modules
and the Go release upstream asks for (from go.dev).

Supported architectures:
- amd64 (x86_64) - All supported distributions
- arm64 (aarch64) - All supported distributions

Each release is compiled here natively on amd64 and arm64 runners, one
package per suite and architecture (`apptainer_<version>-<build>~<suite>_<arch>.deb`),
each from that suite's source package.

This is an unofficial community project to provide a package that's easy to
install on Debian. If you're looking for the Apptainer source code, see
[apptainer](https://github.com/apptainer/apptainer).

## Install/Update

### The Debian way

> ⚠️ **apt access requires a yearly subscription**
> ([deb.griffo.io](https://deb.griffo.io)). To use this tool for free, download
> the .deb files from the [Releases](https://github.com/dariogriffo/apptainer-debian/releases) page
> and install them manually (see below).

```sh
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://deb.griffo.io/EA0F721D231FDD3A0A17B9AC7808B4DD62C41256.asc | sudo gpg --dearmor --yes -o /etc/apt/keyrings/deb.griffo.io.gpg
echo "deb [signed-by=/etc/apt/keyrings/deb.griffo.io.gpg] https://deb.griffo.io/apt $(lsb_release -sc 2>/dev/null) main" | sudo tee /etc/apt/sources.list.d/deb.griffo.io.list
sudo apt update
sudo apt install -y apptainer
```

### Manual Installation

1. Download the `.deb` for your distribution release and architecture from
   the [Releases](https://github.com/dariogriffo/apptainer-debian/releases) page
   (`~trixie_amd64`, `~noble_amd64_ubu`...).
2. Install it with apt, so the dependencies are pulled in:

```sh
sudo apt install ./apptainer_<version>~<suite>_<arch>.deb
```

Then, as a regular user:

```sh
apptainer exec docker://alpine cat /etc/alpine-release
```

## Updating

To update to a new version, just follow any of the installation methods above. There's no need to uninstall the old version; it will be updated correctly.

## Building

The build runs in Docker and compiles natively, so build each architecture
on a host of that architecture.

```sh
./build.sh <apptainer_version> <build_version> [suite...]
# Example: ./build.sh 1.6.1 1            # every suite, this host's architecture
# Example: ./build.sh 1.6.1 1 trixie     # one suite
```

`build_src.sh` creates each suite's source package; `build_debian.sh`
compiles one suite's `.deb` from it, and `test_deb.sh <deb> <suite>` installs it
over the suite's own apptainer in a clean container, then builds a SIF from a
busybox root filesystem and runs it as an unprivileged user.

## Roadmap

- [x] Produce a .deb package on GitHub Releases
- [x] Set up a debian mirror for easier updates
- [x] Multi-architecture support (amd64, arm64)

## Disclaimer

- This repo is not open for issues related to Apptainer. This repo is only for _unofficial_ Debian packaging.
