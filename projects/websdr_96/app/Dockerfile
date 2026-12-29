# Cross build environment matching the board: Ubuntu 20.04, gcc 9, glibc 2.31,
# armhf libraries via multiarch. The compiler runs natively on x86; the one host tool the
# build runs (eibi_proc, built for armhf) goes through qemu-user binfmt.
FROM --platform=linux/amd64 ubuntu:20.04
ENV DEBIAN_FRONTEND=noninteractive
RUN dpkg --add-architecture armhf \
 && sed -i 's/^deb /deb [arch=amd64] /' /etc/apt/sources.list \
 && for s in focal focal-updates focal-security; do \
      echo "deb [arch=armhf] http://ports.ubuntu.com/ubuntu-ports $s main restricted universe multiverse" >> /etc/apt/sources.list; \
    done \
 && apt-get update && apt-get install -y --no-install-recommends \
      g++-arm-linux-gnueabihf cmake pkg-config git ca-certificates perl make \
      libc6:armhf libfdk-aac-dev:armhf libgps-dev:armhf libfftw3-dev:armhf libunwind-dev:armhf \
      libsqlite3-dev:armhf libcurl4-openssl-dev:armhf libconfig++-dev:armhf zlib1g-dev:armhf \
 && rm -rf /var/lib/apt/lists/*
COPY toolchain-armhf.cmake /toolchain-armhf.cmake
ENV PKG_CONFIG_LIBDIR=/usr/lib/arm-linux-gnueabihf/pkgconfig:/usr/share/pkgconfig
