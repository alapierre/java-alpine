#!/usr/bin/env bash
set -euo pipefail
source .github/scripts/registry.sh

digest="sha256:$(cat candidate/digest)"
tag=$(cat candidate/tag)
[[ $digest =~ ^sha256:[0-9a-f]{64}$ && $tag =~ ^[0-9][0-9a-z._-]+$ ]]
[[ $tag == *"-b$GITHUB_RUN_ID."* ]]
[[ $(skopeo inspect --raw oci-archive:candidate/image.tar | sha256sum) == "${digest#sha256:}  -" ]]

# Do not promote an old workflow run after master has advanced.
head=$(git ls-remote --exit-code origin refs/heads/master | cut -f1)
[[ $head == "$GITHUB_SHA" ]] || { echo "Stale workflow run"; exit 1; }

printf '%s' "$DOCKER_PASSWORD" | docker login --username "$DOCKER_USERNAME" --password-stdin
unset DOCKER_PASSWORD
trap 'docker logout' EXIT
skopeo copy --all --preserve-digests oci-archive:candidate/image.tar "docker://$IMAGE:$tag"
[[ $(digest_of "$IMAGE:$tag") == "$digest" ]]

# Docker Hub may need time to expose the new OCI signature to readers.
verify_after_signing() {
    local delay status
    for delay in 2 4 8 16 30 60; do
        if verify_release "$@"; then
            return 0
        else
            status=$?
        fi
        # Cosign 3.1.6 returned 10 for "no signatures found".
        # A rejected signature or any other error must stop promotion.
        if (( status != 10 )); then return "$status"; fi
        echo "Signature not visible for $1 yet. Retrying in ${delay}s." >&2
        sleep "$delay"
    done
    verify_release "$@"
}

cosign sign --yes -a "channel=$CHANNEL" "$IMAGE@$digest"
verify_after_signing "$IMAGE@$digest" "$CHANNEL" "$GITHUB_REPOSITORY"

docker buildx imagetools create --tag "$IMAGE:$CHANNEL" "$IMAGE@$digest"
[[ $(digest_of "$IMAGE:$CHANNEL") == "$digest" ]]
echo "Published \`$IMAGE:$tag\` as \`$IMAGE:$CHANNEL\` at \`$digest\`" >> "$GITHUB_STEP_SUMMARY"
echo "release_$CHANNEL=$tag@$digest" >> "$GITHUB_OUTPUT"
