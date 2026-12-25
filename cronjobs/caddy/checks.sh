#!/bin/bash

set -euo pipefail

source "$(dirname "$0")/../libs.sh"

check_commands "docker"

CHECK_PASSED=""
CADDY_IMAGE_NAME="ghcr.io/${GITHUB_REPOSITORY_OWNER,,}/caddy-proxy"
CADDY_VERSION=$(REPOSITORY="caddyserver/caddy" fetch_latest_version)

image="$CADDY_IMAGE_NAME:$CADDY_VERSION"
if [ "$GITHUB_EVENT_NAME" = "workflow_dispatch" ]; then
    log "Manual workflow dispatch detected."
    CHECK_PASSED="true"
elif docker manifest inspect "$image" >/dev/null 2>&1; then
    log "Docker image $image already exists."
    CHECK_PASSED="false"
else
    log "Docker image $image does not exist."
    # shellcheck disable=SC2034
    CHECK_PASSED="true"
fi

log "Check results:"
return_values "CHECK_PASSED" "CADDY_IMAGE_NAME" "CADDY_VERSION"
