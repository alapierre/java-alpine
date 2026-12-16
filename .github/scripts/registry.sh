#!/usr/bin/env bash
# Common registry operations for planning and publishing.
digest_of() {
    local digest
    digest=$(docker buildx imagetools inspect "$1" --format '{{.Manifest.Digest}}') || return 1
    [[ $digest =~ ^sha256:[0-9a-f]{64}$ ]] || return 1
    echo "$digest"
}

verify_release() {
    local ref=$1 expected=$2 repository=$3
    cosign verify --certificate-oidc-issuer https://token.actions.githubusercontent.com \
        --certificate-identity "https://github.com/$repository/.github/workflows/release.yaml@refs/heads/master" \
        -a "channel=$expected" "$ref" >/dev/null
}
