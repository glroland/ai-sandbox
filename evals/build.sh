#!/usr/bin/env bash
# Build the extended OpenShift AI workbench image from ./Containerfile.
#
# Usage:
#   ./build.sh                          # build model-factory-workbench:$(date +%Y%m%d)-latest
#   IMAGE=quay.io/me/wb TAG=1.0 ./build.sh
#   PUSH=1 IMAGE=quay.io/me/wb ./build.sh
#   BASE_IMAGE=registry.redhat.io/... ./build.sh
#
# Env vars:
#   IMAGE       image name            (default: model-factory-workbench)
#   TAG         image tag             (default: <yyyymmdd>-latest, today's date)
#   BASE_IMAGE  override base image   (default: Containerfile's ARG)
#   ENGINE      podman|docker         (default: auto-detect, podman preferred)
#   PUSH        1 to push after build (default: 0)
#   EXTRA_ARGS  extra args passed to the build command
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

IMAGE="${IMAGE:-model-factory-workbench}"
TAG="${TAG:-$(date +%Y%m%d)-latest}"
PUSH="${PUSH:-0}"
CONTAINERFILE="${CONTAINERFILE:-Containerfile}"

if [[ -z "${ENGINE:-}" ]]; then
  if command -v podman >/dev/null 2>&1; then ENGINE=podman
  elif command -v docker >/dev/null 2>&1; then ENGINE=docker
  else
    echo "error: neither podman nor docker found on PATH" >&2
    echo "note: a running OpenShift AI workbench has no container runtime; run this on a build host." >&2
    exit 1
  fi
fi

[[ -f "$CONTAINERFILE" ]] || { echo "error: $CONTAINERFILE not found" >&2; exit 1; }

args=(build -f "$CONTAINERFILE" -t "${IMAGE}:${TAG}")
[[ -n "${BASE_IMAGE:-}" ]] && args+=(--build-arg "BASE_IMAGE=${BASE_IMAGE}")
# shellcheck disable=SC2206
[[ -n "${EXTRA_ARGS:-}" ]] && args+=(${EXTRA_ARGS})
args+=(.)

echo ">> ${ENGINE} ${args[*]}"
"$ENGINE" "${args[@]}"

if [[ "$PUSH" == "1" ]]; then
  echo ">> ${ENGINE} push ${IMAGE}:${TAG}"
  "$ENGINE" push "${IMAGE}:${TAG}"
fi

echo "Built ${IMAGE}:${TAG}"
