#!/bin/bash

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >&2
}

error() {
    log "Error: $*"
}

retry() {
    local max_attempts="$1"
    shift
    local cmd="$*"

    local attempt=1
    until $cmd; do
        if ((attempt >= max_attempts)); then
            error "Command failed after $max_attempts attempts."
            return 1
        fi

        ((attempt++))
        log "Retrying ($attempt/$max_attempts)..."
        sleep 1
    done
}

return_values() {
    if (($# == 0)); then
        error "No variable names provided."
        return 1
    fi

    local name value
    local -a output_lines=()
    for name in "$@"; do
        if [[ ! -v $name ]]; then
            error "Variable '$name' is not set."
            return 1
        fi

        value=${!name}
        if [[ "$value" == *$'\n'* || "$value" == *$'\r'* ]]; then
            error "Variable '$name' contains a line break."
            return 1
        fi

        output_lines+=("$name=$value")
    done

    for value in "${output_lines[@]}"; do
        log "$value"
    done

    printf '%s\n' "${output_lines[@]}" >>"$GITHUB_OUTPUT"
}

check_commands() {
    for cmd in "$@"; do
        if ! command -v "$cmd" &>/dev/null; then
            error "Command '$cmd' is not available."
            exit 1
        fi
    done
}

check_environment_variables() {
    for var in "$@"; do
        if [ -z "${!var:-}" ]; then
            error "Environment variable '$var' is not set."
            exit 1
        fi
    done
}

_fetch_latest_release_tag() {
    local tag
    tag=$(gh release view --repo "$REPOSITORY" --json tagName --jq .tagName)

    if [ -z "$tag" ]; then
        error "Failed to fetch latest release tag for repository '$REPOSITORY'"
        return 1
    fi

    echo "$tag"
}

_fetch_all_release_tags() {
    local tags
    if ! tags=$(gh api --paginate "repos/$REPOSITORY/releases" --jq '.[].tag_name'); then
        error "Failed to fetch release tags for repository '$REPOSITORY'"
        return 1
    fi

    echo "$tags"
}

fetch_latest_tag() {
    check_environment_variables "REPOSITORY"
    check_commands "gh"

    retry 3 _fetch_latest_release_tag
}

fetch_all_tags() {
    check_environment_variables "REPOSITORY"
    check_commands "gh"

    retry 3 _fetch_all_release_tags
}

fetch_latest_version() {
    local tag
    tag=$(fetch_latest_tag)

    local version="${tag#v}"
    if [ -z "$version" ]; then
        error "Failed to extract version from tag '$tag'"
        return 1
    fi

    echo "$version"
}

fetch_all_versions() {
    local tags
    tags=$(fetch_all_tags)

    local versions=()
    for tag in $tags; do
        local version="${tag#v}"
        if [ -z "$version" ]; then
            error "Failed to extract version from tag '$tag'"
            return 1
        fi
        versions+=("$version")
    done

    echo "${versions[@]}"
}
