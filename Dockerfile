# syntax=docker/dockerfile:1
ARG VERSION=unknown
FROM alpine:3.22@sha256:49340b346798875b5592e5d420241f2f9cfba5f47e62ebb1446a1b34734e898f AS toolchain-musl
RUN apk add --no-cache \
      build-base linux-headers pkgconf \
      openssl-dev openssl-libs-static \
      libffi-dev \
      sqlite-dev sqlite-static \
      zlib-dev zlib-static

FROM toolchain-musl AS build-musl
RUN apk add --no-cache ruby tar xz
COPY scripts/build.sh /usr/local/bin/spinel-build
COPY spinel-dist.tar.xz /src/
ARG VERSION
ARG TARGETARCH
RUN case "$TARGETARCH" in amd64) a=x86_64 ;; arm64) a=aarch64 ;; *) a=$TARGETARCH ;; esac; \
    sh /usr/local/bin/spinel-build /src/spinel-dist.tar.xz /out "spinel-${VERSION}-${a}-linux-musl" static

FROM scratch AS dist-musl
COPY --from=build-musl /out/ /

FROM debian:bookworm-slim@sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e AS build-gnu
# renovate: datasource=rubygems depName=prism
ARG PRISM_GEM_VERSION=2.3.0
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential pkg-config ca-certificates xz-utils \
      libssl-dev libffi-dev libsqlite3-dev zlib1g-dev libcrypt-dev \
      ruby ruby-dev \
 && rm -rf /var/lib/apt/lists/* \
 && if ! ruby -rprism -e1 2>/dev/null; then gem install --no-document prism -v "$PRISM_GEM_VERSION"; fi
COPY scripts/build.sh /usr/local/bin/spinel-build
COPY spinel-dist.tar.xz /src/
ARG VERSION
ARG TARGETARCH
RUN case "$TARGETARCH" in amd64) a=x86_64 ;; arm64) a=aarch64 ;; *) a=$TARGETARCH ;; esac; \
    OPT="-O2 -D_GNU_SOURCE" sh /usr/local/bin/spinel-build /src/spinel-dist.tar.xz /out "spinel-${VERSION}-${a}-linux-gnu" dynamic

FROM scratch AS dist-gnu
COPY --from=build-gnu /out/ /

FROM ubuntu:24.04@sha256:168a88cc61bdd95c8f871e3903d4e0a525e340c2b28a70dadd6d1503ecc7c391 AS test-gnu
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential libcrypt-dev libssl-dev zlib1g-dev \
 && rm -rf /var/lib/apt/lists/*
COPY scripts/smoke-test.sh /usr/local/bin/spinel-smoke-test
COPY --from=build-gnu /out/ /tmp/dist/
RUN mkdir -p /tmp/unpacked && tar -C /tmp/unpacked -xzf /tmp/dist/*.tar.gz \
 && sh /usr/local/bin/spinel-smoke-test /tmp/unpacked/*/bin

FROM toolchain-musl AS image
RUN apk add --no-cache git
COPY --from=build-musl /opt/spinel /opt/spinel
ENV PATH=/opt/spinel/bin:$PATH
WORKDIR /work
CMD ["spinel", "--help"]

FROM image AS test-musl
COPY scripts/smoke-test.sh /usr/local/bin/spinel-smoke-test
COPY --from=build-musl /out/ /tmp/dist/
RUN sh /usr/local/bin/spinel-smoke-test \
 && mkdir -p /tmp/unpacked && tar -C /tmp/unpacked -xzf /tmp/dist/*.tar.gz \
 && sh /usr/local/bin/spinel-smoke-test /tmp/unpacked/*/bin

FROM image
