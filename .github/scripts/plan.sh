#!/usr/bin/env bash
set -euo pipefail
source .github/scripts/registry.sh

base_digest=$(digest_of lapierre/alpine:3)
base="lapierre/alpine@$base_digest"
verify_release "$base" 3 alapierre/alpine
channels=(11 17 21 25)
case "${JDK:-all}" in
    all) ;;
    11|17|21|25) channels=("$JDK") ;;
    *) exit 1 ;;
esac
echo "base=$base" >> "$GITHUB_OUTPUT"

# Only run package checks inside a previously verified release.
selected=()
for channel in "${channels[@]}"; do
    if [[ $GITHUB_EVENT_NAME != schedule ]]; then
        selected+=("$channel")
        continue
    fi
    current="$IMAGE@$(digest_of "$IMAGE:$channel")"
    verify_release "$current" "$channel" "$GITHUB_REPOSITORY"
    index=$(docker buildx imagetools inspect --raw "$current")
    previous_base=$(jq -er '.annotations["org.opencontainers.image.base.digest"]' <<< "$index")
    revision=$(jq -er '.annotations["org.opencontainers.image.revision"]' <<< "$index")
    if [[ $base_digest != "$previous_base" || $GITHUB_SHA != "$revision" ]]; then
        selected+=("$channel")
        continue
    fi
    for platform in ${PLATFORMS//,/ }; do
        updates=$(docker run --rm --platform "$platform" --pull=always "$current" sh -ec '
            apk update >/dev/null
            apk version -l "<"
        ' | awk '$2 == "<" {print}')
        if [[ -n $updates ]]; then
            echo "$platform updates for $channel: $updates"
            selected+=("$channel")
            break
        fi
    done
done
matrix=$(jq -cn --args '$ARGS.positional' "${selected[@]}")
echo "channels=$matrix" | tee -a "$GITHUB_OUTPUT"
echo "Base \`$base\`, channels \`$matrix\`" >> "$GITHUB_STEP_SUMMARY"
