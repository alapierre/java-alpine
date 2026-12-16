#!/usr/bin/env bash
set -euo pipefail

: "${DT_API_KEY:?Missing DT_API_KEY secret}"
tag=$(cat reports/tag)
response=$(mktemp)
trap 'rm -f "$response"' EXIT
for platform in ${PLATFORMS//,/ }; do
    arch=${platform#linux/}
    project="java-alpine:$CHANNEL"
    if [[ $arch != amd64 ]]; then project="$project-$arch"; fi
    echo "Sending $project ($tag, $platform) to Dependency-Track"
    status=$(curl --show-error --silent --max-time 60 \
        --output "$response" --write-out '%{http_code}' \
        -X POST https://dtrack.itrust.dev/api/v1/bom \
        -H "Accept: application/json" -H "X-Api-Key: $DT_API_KEY" \
        -F "isLatest=true" -F "autoCreate=true" \
        -F "projectName=$project" -F "projectVersion=$tag" \
        -F "parentUUID=485c7fac-f4ac-4c5b-a692-9ba97bfc9d47" \
        -F "bom=@dtrack/$arch.cdx.json;type=application/json")
    if [[ $status != 2?? ]]; then
        echo "::error::Dependency-Track rejected $project ($platform), HTTP $status"
        # Log bounded validation details only. Do not dump raw server responses.
        jq -ac '{title,detail,errors}' "$response" 2>/dev/null | cut -c1-1500 || true
        exit 1
    fi
    jq -e '.token | type == "string" and length > 0' "$response" >/dev/null || {
        echo "::error::Missing Dependency-Track processing token for $project"
        exit 1
    }
done
