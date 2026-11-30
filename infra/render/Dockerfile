# Retain the verified Ubuntu linux/amd64 manifest from the existing adapter.
FROM ubuntu:24.04@sha256:9a04f13b3f80ef056361e30868593b1cfd2279fe19e4081cb93a90bf56819d6a AS build
ENV DEBIAN_FRONTEND=noninteractive PYTHONDONTWRITEBYTECODE=1
# Host packages precede commit-specific arguments so source updates reuse this
# layer. Apt retains its default signed-index and package-hash checks.
RUN apt-get -o Acquire::Retries=2 -o Acquire::http::Timeout=30 update -q && \
    apt-get install -y --no-install-recommends \
      ca-certificates git git-lfs python3 python3-yaml nodejs sudo curl unzip xz-utils \
      blender python3-numpy python3-scipy python3-pil ffmpeg xvfb xauth mesa-utils \
      libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libxxf86vm1 libsm6 libxrender1 \
      libasound2t64 libgl1-mesa-dri libvulkan1 libxkbcommon0 fontconfig && \
    mkdir -p /work/host-prerequisites && \
    dpkg-query -W > /work/host-prerequisites/installed-system-packages.tsv
ARG RENDER
ARG RENDER_GIT_COMMIT
ARG RENDER_GIT_REPO_SLUG
ARG RENDER_SERVICE_ID
# Optional independent pin; ordinary builds use Render's actual selected commit.
ARG IMPERATHEN_EXPECTED_SOURCE_SHA
ARG IMPERATHEN_CLOUD_RECIPE=release
ARG IMPERATHEN_CLOUD_JOB=build
RUN test "$RENDER" = true && \
    test "$RENDER_GIT_REPO_SLUG" = Ullmann27/Imperathen && \
    test "${IMPERATHEN_EXPECTED_SOURCE_SHA:-$RENDER_GIT_COMMIT}" = "$RENDER_GIT_COMMIT" && \
    printf '%s\n' "$RENDER_GIT_COMMIT" | grep -Eq '^[0-9a-f]{40}$' && \
    git init /work/source && \
    git -C /work/source remote add origin https://github.com/Ullmann27/Imperathen.git && \
    git -C /work/source fetch --depth=1 --no-tags origin "$RENDER_GIT_COMMIT" && \
    git -C /work/source checkout --detach FETCH_HEAD && \
    test "$(git -C /work/source rev-parse HEAD)" = "$RENDER_GIT_COMMIT" && \
    git -C /work/source submodule update --init --recursive && \
    git -C /work/source lfs pull
WORKDIR /work/source
# The original signer is optional, private and never a Docker ARG. The unchanged
# workflow uses a separately identified QA package if it is absent.
# Cache namespaces derive from both toolchain locks and are reverified in full.
RUN --mount=type=cache,id=imperathen-android-tools,target=/opt/imperathen-cache,sharing=locked \
    --mount=type=secret,id=imperathen-signing_json,dst=/run/secrets/imperathen-signing.json \
    python3 -B infra/render/run_build.py --cache /opt/imperathen-cache --public /public

FROM ubuntu:24.04@sha256:9a04f13b3f80ef056361e30868593b1cfd2279fe19e4081cb93a90bf56819d6a
RUN apt-get -o Acquire::Retries=2 -o Acquire::http::Timeout=30 update -q && \
    apt-get install -y --no-install-recommends python3 && rm -rf /var/lib/apt/lists/*
COPY --from=build /public/ /public/
COPY --from=build /work/source/infra/render/status_server.py /app/status_server.py
USER 65534:65534
EXPOSE 10000
CMD ["python3", "-B", "/app/status_server.py"]


