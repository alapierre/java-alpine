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

# Pull each platform by its own manifest. Docker's classic image store cannot
# associate the same index digest with multiple local images.
platform_digest() {
    jq -er --arg platform "$1" '
        [.manifests[]
         | select(.platform | [.os, .architecture, (.variant // empty)] | join("/") == $platform)
         | .digest]
        | if length != 1 then error("Expected one manifest for \($platform)")
          elif (.[0] | test("^sha256:[0-9a-f]{64}$")) then .[0]
          else error("Invalid manifest digest for \($platform)") end
    '
}
