# Build Stage
FROM debian:trixie-slim AS builder

ARG REDIS_VERSION

# Build dependencies (TLS, systemd and Rust modules are disabled, so no libssl/systemd/cargo needed)
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    gcc \
    g++ \
    libc6-dev \
    make \
    pkg-config \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

# Download Redis
RUN test -n "${REDIS_VERSION}" || (echo "REDIS_VERSION build-arg is required" && exit 1) && \
    curl -fsSL https://github.com/redis/redis/archive/refs/tags/${REDIS_VERSION}.tar.gz \
    | tar xz --strip-components=1

# Build static redis-server (without modules, which need rust) and redis-cli
# (separate make calls: a single call with both targets races on the parallel jemalloc configure)
ARG MAKE_OPTS="BUILD_STATIC=yes BUILD_WITH_SYSTEMD=no BUILD_WITH_MODULES=no BUILD_TLS=no DISABLE_WERRORS=yes"
RUN make redis-server ${MAKE_OPTS} -j"$(nproc)" && \
    make redis-cli ${MAKE_OPTS} -j"$(nproc)" && \
    strip src/redis-server src/redis-cli && \
    mkdir /data-empty

# Final Stage
FROM gcr.io/distroless/base-nossl-debian13:nonroot

ARG REDIS_VERSION

LABEL org.opencontainers.image.title="redis-from-source" \
      org.opencontainers.image.description="Static Redis server and CLI built from source" \
      org.opencontainers.image.version="${REDIS_VERSION}" \
      org.opencontainers.image.vendor="wlanboy" \
      org.opencontainers.image.source="https://github.com/wlanboy/redis-from-source" \
      org.opencontainers.image.licenses="Apache-2.0" \
      org.opencontainers.image.base.name="gcr.io/distroless/base-nossl-debian13:nonroot"

# Redis binaries
COPY --from=builder /build/src/redis-server /usr/local/bin/redis-server
COPY --from=builder /build/src/redis-cli /usr/local/bin/redis-cli

# Writable data directory for the nonroot user (65532)
COPY --from=builder --chown=65532:65532 /data-empty /data
WORKDIR /data
VOLUME ["/data"]

USER 65532:65532
EXPOSE 6379 9121

ENTRYPOINT ["/usr/local/bin/redis-server"]
CMD ["/etc/redis.conf"]
