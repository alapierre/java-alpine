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

# Show up to five upgrades from the first platform that triggered the build.
apk_reason() {
    awk -v platform="$1" '
        BEGIN { printf "APK updates available on `%s`", platform }
        NF == 3 && $1 ~ /^[A-Za-z0-9._+~-]+$/ && $3 ~ /^[A-Za-z0-9._+~-]+$/ && shown < 5 {
            printf "%s`%s` → `%s`", (shown++ ? ", " : " — "), $1, $3
        }
        END { if (NR > shown) printf " (+%d more)", NR - shown }
    '
}

plan_channel() {
    local channel=$1 current index previous_base revision platform manifest_digest updates
    case "$GITHUB_EVENT_NAME" in
        push) reason="Push to \`master\`"; return ;;
        workflow_dispatch) reason="Manual rebuild"; return ;;
        pull_request) reason="Pull request validation"; return ;;
        schedule) ;;
        *) echo "Unexpected event $GITHUB_EVENT_NAME" >&2; exit 1 ;;
    esac
    current="$IMAGE@$(digest_of "$IMAGE:$channel")"
    verify_release "$current" "$channel" "$GITHUB_REPOSITORY"
    index=$(docker buildx imagetools inspect --raw "$current")
    previous_base=$(jq -er '.annotations["org.opencontainers.image.base.digest"]' <<< "$index")
    revision=$(jq -er '.annotations["org.opencontainers.image.revision"]' <<< "$index")
    if [[ $base_digest != "$previous_base" ]]; then
        reason="Alpine base image changed"
        if [[ $previous_base =~ ^sha256:[0-9a-f]{64}$ ]]; then
            reason+=" \`${previous_base:7:12}\` → \`${base_digest:7:12}\`"
        fi
    fi
    if [[ $GITHUB_SHA != "$revision" ]]; then
        reason+="${reason:+. }Source commit changed"
        if [[ $revision =~ ^[0-9a-f]{40}$ ]]; then
            reason+=" \`${revision:0:12}\` → \`${GITHUB_SHA:0:12}\`"
        fi
    fi
    if [[ -n $reason ]]; then return; fi

    # Only run package checks inside a previously verified release.
    for platform in ${PLATFORMS//,/ }; do
        manifest_digest=$(platform_digest "$platform" <<< "$index")
        updates=$(docker run --rm --platform "$platform" --pull=always "$IMAGE@$manifest_digest" sh -ec '
            apk update >/dev/null
            apk version -l "<"
        ' | awk '$2 == "<" {print}')
        if [[ -n $updates ]]; then
            echo "$platform updates for $channel: $updates"
            reason=$(apk_reason "$platform" <<< "$updates")
            break
        fi
    done
}

# Keep the release reason tied to the channel selected by this plan.
reasons='{}'
for channel in "${channels[@]}"; do
    reason=""
    plan_channel "$channel"
    if [[ -n $reason ]]; then
        reasons=$(jq -c --arg channel "$channel" --arg reason "$reason" '.[$channel] = $reason' <<< "$reasons")
    fi
    echo "- \`$IMAGE:$channel\` — ${reason:-no changes}" >> "$GITHUB_STEP_SUMMARY"
done
matrix=$(jq -c 'keys_unsorted' <<< "$reasons")
echo "reasons=$reasons" >> "$GITHUB_OUTPUT"
echo "channels=$matrix" | tee -a "$GITHUB_OUTPUT"
echo "Base \`$base\`, channels \`$matrix\`" >> "$GITHUB_STEP_SUMMARY"
