# Rill for Cloudron: a thin packaging layer.
# The official Rill binary is copied unmodified from the upstream image, pinned by digest.
# Final stage is cloudron/base so the platform tooling (gosu, web terminal, debug mode) works.

ARG RILL_VERSION=0.92.1

FROM docker.io/rilldata/rill:v0.92.1@sha256:4a9b7c8729ab9fa4fff640c4023739d31690e2b77323b48dfbe95b018983afc6 AS rill

FROM docker.io/cloudron/base:6.0.1@sha256:7b1e729960c3ca312d26e886917ba89483241bba0219ff292858e10d9d5768ee

ARG RILL_VERSION
LABEL org.opencontainers.image.source=https://github.com/mydalat/cloudron-rill
ENV RILL_VERSION=${RILL_VERSION}

COPY --from=rill /usr/local/bin/rill /app/code/rill

# Build gate: the binary must resolve all libraries on this base and report the pinned version.
RUN set -eux; \
    if ldd /app/code/rill | grep -q 'not found'; then ldd /app/code/rill; exit 1; fi; \
    /app/code/rill version | grep -F "${RILL_VERSION}"

COPY start.sh sync.sh run-rill.sh env.sh.template nginx.conf supervisord.conf /app/pkg/
RUN chmod 0755 /app/pkg/start.sh /app/pkg/sync.sh /app/pkg/run-rill.sh && git --version && ssh -V \
    && nginx -t -c /app/pkg/nginx.conf 2>&1 | tail -1 || true


# CMD, never ENTRYPOINT: keeps Cloudron debug mode usable.
CMD [ "/app/pkg/start.sh" ]
