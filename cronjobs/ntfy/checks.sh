#!/bin/bash

set -e

source "$(dirname "$0")/../libs.sh"

version=$(REPOSITORY="binwiederhier/ntfy-android" fetch_latest_version)

CHECK_PASSED="true"
NTFY_VERSION="v$version"
NTFY_TAG="ntfy-$NTFY_VERSION"

self_tags=$(REPOSITORY="$GITHUB_REPOSITORY" fetch_all_tags)
for self_tag in $self_tags; do
    if [ "$self_tag" = "$NTFY_TAG" ]; then
        # shellcheck disable=SC2034
        CHECK_PASSED="false"
        break
    fi
done

log "Check results:"
return_values "CHECK_PASSED" "NTFY_VERSION" "NTFY_TAG"
