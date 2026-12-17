# Build + repack container for hassmic (echo-dot-assist) on the Echo Dot 3 refresh (crumpet).
#
# Must be linux/amd64: the NDK r21e toolchain ships a linux-x86_64 clang only, and the
# echo-dot-assist Makefile hard-codes that path.  On Apple Silicon this runs under OrbStack's
# amd64 emulation.
#
# Run it PRIVILEGED so the squashfs repack can preserve the stock files' SELinux contexts
# (security.selinux xattrs) and ownership; an unprivileged repack drops them and the Echo will
# not boot.  The NDK is Google's official artifact (sha256 pinned below), not a third-party image.
#
#   docker build --platform linux/amd64 -t echo-hassmic-build docker/
#   docker run --rm -it --privileged -v "$PWD/echo-dot-assist":/work echo-hassmic-build
#
# Base is 24.04 for squashfs-tools 4.6.1: install-system-ubi.sh writes its pseudo-file list in the
# lower-case `d`/`f`/`x` form, which 4.5 (22.04) rejects; 4.6.1 accepts it and, run privileged,
# round-trips ownership and security.selinux xattrs intact.
FROM --platform=linux/amd64 ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential make git unzip curl ca-certificates xz-utils file \
      squashfs-tools attr e2fsprogs adb \
      python3 python3-pip libopus-dev zlib1g-dev sudo \
    && rm -rf /var/lib/apt/lists/*

# install-system-ubi.sh's pre-flight runs `unsquashfs -version`, which exits 1 on squashfs-tools
# >=4.5 (it prints the version, then reports no filesystem argument) and so trips the script's
# "must run as root" guard even though the tool works.  Make that one bare invocation exit 0 and
# pass every other call straight through, so the project script runs unmodified.
RUN mv /usr/bin/unsquashfs /usr/bin/unsquashfs.real \
    && printf '#!/bin/sh\nif [ "$1" = "-version" ] && [ "$#" -eq 1 ]; then /usr/bin/unsquashfs.real -version; exit 0; fi\nexec /usr/bin/unsquashfs.real "$@"\n' > /usr/bin/unsquashfs \
    && chmod +x /usr/bin/unsquashfs

# Android NDK r21e (official). Pinned by sha256.
ARG NDK_ZIP=android-ndk-r21e-linux-x86_64.zip
ARG NDK_SHA256=ad7ce5467e18d40050dc51b8e7affc3e635c85bd8c59be62de32352328ed467e
RUN curl -fsSL -o /tmp/ndk.zip "https://dl.google.com/android/repository/${NDK_ZIP}" \
    && echo "${NDK_SHA256}  /tmp/ndk.zip" | sha256sum -c - \
    && unzip -q /tmp/ndk.zip -d /opt \
    && rm /tmp/ndk.zip

# The Makefile takes NDK ?= $(CURDIR)/toolchain/android-ndk-r21e; override it to the baked-in copy:
#   make DEVICE=crumpet NDK=/opt/android-ndk-r21e
ENV NDK=/opt/android-ndk-r21e

WORKDIR /work
