#!/usr/bin/env bash
set -euo pipefail

tag=$(cat reports/tag)
for platform in ${PLATFORMS//,/ }; do
    arch=${platform#linux/}
    project="java-alpine:$CHANNEL"
    if [[ $arch != amd64 ]]; then project="$project-$arch"; fi
    curl --fail --show-error --silent --max-time 60 \
        -X POST https://dtrack.itrust.dev/api/v1/bom \
        -H "X-Api-Key: $DT_API_KEY" \
        -F "isLatest=true" -F "autoCreate=true" \
        -F "projectName=$project" -F "projectVersion=$tag" \
        -F "parentUUID=485c7fac-f4ac-4c5b-a692-9ba97bfc9d47" \
        -F "bom=@reports/$arch.cdx.json;type=application/json"
done
