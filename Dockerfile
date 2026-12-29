ARG BASE_IMAGE=debian:trixie
FROM ${BASE_IMAGE}
ARG DSC

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        debhelper \
        devscripts \
        equivs \
        dpkg-dev \
        ca-certificates \
        curl \
        python3 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build
COPY apptainer_* /build/
RUN dpkg-source -x "${DSC}" src

# Go from go.dev, at the version upstream's mconfig names
# (hstgo_preferred_version): no suite ships it. Checked against the sha256
# go.dev publishes. debian/rules finds it under /opt/go.
RUN set -eu; \
    GO_VERSION=$(sed -n 's/^hstgo_preferred_version="\(.*\)"$/\1/p' src/mconfig); \
    GO_ARCH=$(dpkg --print-architecture); \
    FILE="go${GO_VERSION}.linux-${GO_ARCH}.tar.gz"; \
    curl -fsSL -o /tmp/go.json 'https://go.dev/dl/?mode=json&include=all'; \
    SHA=$(python3 -I -c 'import json,sys; print(next(f["sha256"] for r in json.load(open("/tmp/go.json")) for f in r["files"] if f["filename"] == sys.argv[1]))' "$FILE"); \
    curl -fsSL -o /tmp/go.tar.gz "https://go.dev/dl/${FILE}"; \
    echo "${SHA}  /tmp/go.tar.gz" | sha256sum -c -; \
    tar -C /opt -xzf /tmp/go.tar.gz; \
    rm -f /tmp/go.tar.gz /tmp/go.json; \
    /opt/go/bin/go version

WORKDIR /build/src
RUN apt-get update \
    && mk-build-deps --install --remove --tool 'apt-get -y --no-install-recommends' debian/control \
    && rm -rf /var/lib/apt/lists/*

RUN dpkg-buildpackage -b -us -uc

RUN mkdir -p /out && cp /build/*.deb /out/
