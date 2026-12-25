#!/bin/bash

set -euo pipefail

source "$(dirname "$0")/../libs.sh"

check_environment_variables \
    "NTFY_REPO_PATH" \
    "NTFY_TAG" \
    "NTFY_APP_BASE_URL" \
    "NTFY_GOOGLE_SERVICES_JSON" \
    "NTFY_KEYSTORE_BASE64"

OUTPUT_DIR="$NTFY_REPO_PATH/builds"
UNSIGNED_APK_FILE="$OUTPUT_DIR/$NTFY_TAG-unsigned.apk"
SIGNED_APK_FILE="$OUTPUT_DIR/$NTFY_TAG.apk"
mkdir -p "$OUTPUT_DIR"

TMP_DIR=$(mktemp -d)
KEYSTORE_FILE="$TMP_DIR/keystore.jks"
GOOGLE_SERVICES_FILE="$NTFY_REPO_PATH/app/google-services.json"

prepare_build_inputs() {
    log "Preparing Android build inputs."

    printf '%s\n' "$NTFY_GOOGLE_SERVICES_JSON" >"$GOOGLE_SERVICES_FILE" &&
        printf '%s' "$NTFY_KEYSTORE_BASE64" | base64 --decode >"$KEYSTORE_FILE" || return 1

    local escaped
    escaped=$(printf '%s\n' "$NTFY_APP_BASE_URL" | sed -e 's/[\/&]/\\&/g') &&
        sed -i "s/>https:\\/\\/ntfy.sh</>$escaped</" "$NTFY_REPO_PATH/app/src/main/res/values/values.xml"
}

build_apk() {
    log "Building ntfy Android APK."

    (
        cd "$NTFY_REPO_PATH" &&
            ./gradlew --build-cache assemblePlayRelease >&2
    ) &&
        cp "$NTFY_REPO_PATH/app/build/outputs/apk/play/release/app-play-release-unsigned.apk" "$UNSIGNED_APK_FILE"
}

sign_apk() {
    log "Signing ntfy Android APK."

    local apksigner="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}/build-tools/36.0.0/apksigner"

    local args=(
        --ks "$KEYSTORE_FILE"
    )

    if [[ -n "${NTFY_KEYSTORE_PASSWORD:-}" ]]; then
        args+=("--ks-pass" "env:NTFY_KEYSTORE_PASSWORD")
    fi

    if [[ -n "${NTFY_KEY_ALIAS:-}" ]]; then
        args+=("--ks-key-alias" "$NTFY_KEY_ALIAS")
    fi

    if [[ -n "${NTFY_KEY_PASSWORD:-}" ]]; then
        args+=("--key-pass" "env:NTFY_KEY_PASSWORD")
    fi

    "$apksigner" sign --out "$SIGNED_APK_FILE" "${args[@]}" "$UNSIGNED_APK_FILE" &&
        "$apksigner" verify "$SIGNED_APK_FILE"
}

cleanup() {
    rm -f "$GOOGLE_SERVICES_FILE"
    rm -rf "$TMP_DIR"
}

main() {
    trap 'cleanup' EXIT

    if ! prepare_build_inputs; then
        error "Failed to prepare Android build inputs."
        exit 1
    fi

    if ! build_apk; then
        error "Failed to build Android APK."
        exit 1
    fi

    if ! sign_apk; then
        error "Failed to sign Android APK."
        exit 1
    fi

    log "Check results:"
    return_values "SIGNED_APK_FILE"

    cleanup
    trap - EXIT
    exit 0
}

main "$@"
