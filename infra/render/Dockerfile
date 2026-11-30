# Ubuntu's actual linux/amd64 manifest for 24.04, read from the official Docker
# Hub library/ubuntu tag API on 2026-11-30. Package versions are recorded at build.
FROM ubuntu:24.04@sha256:9a04f13b3f80ef056361e30868593b1cfd2279fe19e4081cb93a90bf56819d6a AS build
ARG RENDER
ARG RENDER_GIT_COMMIT
ARG RENDER_GIT_REPO_SLUG
ARG RENDER_SERVICE_ID
ARG IMPERATHEN_EXPECTED_SOURCE_SHA
ARG IMPERATHEN_CLOUD_RECIPE=release
ARG IMPERATHEN_CLOUD_JOB=build
ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONDONTWRITEBYTECODE=1 \
    JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64 \
    JAVA_HOME_17_X64=/usr/lib/jvm/java-17-openjdk-amd64 \
    ANDROID_HOME=/opt/imperathen-android-sdk \
    ANDROID_SDK_ROOT=/opt/imperathen-android-sdk
RUN apt-get update -q && apt-get install -y --no-install-recommends \
    ca-certificates git git-lfs python3 python3-yaml
RUN test "$RENDER" = true && \
    test "$RENDER_GIT_REPO_SLUG" = Ullmann27/Imperathen && \
    test "$RENDER_GIT_COMMIT" = "$IMPERATHEN_EXPECTED_SOURCE_SHA" && \
    printf '%s\n' "$IMPERATHEN_EXPECTED_SOURCE_SHA" | grep -Eq '^[0-9a-f]{40}$' && \
    git init /work/source && \
    git -C /work/source remote add origin https://github.com/Ullmann27/Imperathen.git && \
    git -C /work/source fetch --depth=1 --no-tags origin "$IMPERATHEN_EXPECTED_SOURCE_SHA" && \
    git -C /work/source checkout --detach FETCH_HEAD && \
    test "$(git -C /work/source rev-parse HEAD)" = "$IMPERATHEN_EXPECTED_SOURCE_SHA" && \
    git -C /work/source submodule update --init --recursive && \
    git -C /work/source lfs pull
# The existing bootstrap writes an infrastructure receipt outside the pristine
# product checkout. It does not receive fabricated GitLab CI variables.
WORKDIR /work/host-prerequisites
RUN bash /work/source/tools/ci/gitlab_bootstrap.sh full && \
    python3 -B /work/source/tools/ci/gitlab_android_sdk.py \
      --root "$ANDROID_HOME" --report /work/host-prerequisites/android-sdk.json
WORKDIR /work/source
# No original signing key, API token or secret is accepted as a Docker ARG.
# A failed original gate fails this Docker build. There is no snapshot fallback.
RUN python3 -B tools/ci/cloud_workflow.py --provider render \
      --source-root /work/source --expected-source-sha "$IMPERATHEN_EXPECTED_SOURCE_SHA" \
      --recipe "$IMPERATHEN_CLOUD_RECIPE" --kind "$IMPERATHEN_CLOUD_JOB" \
      --output /work/source/artifacts/cloud && \
    python3 -B infra/render/publish_status.py \
      --result /work/source/artifacts/cloud/result.json --output /public/status.json

FROM ubuntu:24.04@sha256:9a04f13b3f80ef056361e30868593b1cfd2279fe19e4081cb93a90bf56819d6a
RUN apt-get update -q && apt-get install -y --no-install-recommends python3 && \
    rm -rf /var/lib/apt/lists/*
COPY --from=build /public/status.json /public/status.json
COPY --from=build /work/source/infra/render/status_server.py /app/status_server.py
USER 65534:65534
EXPOSE 10000
CMD ["python3", "-B", "/app/status_server.py"]

