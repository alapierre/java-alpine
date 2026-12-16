#!/usr/bin/env bash
set -euo pipefail

tag=$(cat reports/tag)
[[ $PUBLISHED == "$tag@sha256:$(cat reports/digest)" ]]
# Dependency-Track 4.13.6 accepts at most CycloneDX 1.6. Keep the original
# Trivy SBOMs for GitHub releases and convert only the copies for upload.
cli=cyclonedx/cyclonedx-cli@sha256:252c2e26f468c25fea1e63ecde1bc3198ad6e9dbb57f5ed3236bddcb2281b3a7 # 0.33.1
mkdir -p dtrack
for platform in ${PLATFORMS//,/ }; do
    arch=${platform#linux/}
    input="reports/$arch.cdx.json"
    output="dtrack/$arch.cdx.json"
    echo "Preparing CycloneDX 1.6 for $tag ($platform)"
    docker run --rm -i --network none "$cli" convert --input-format json \
        --output-format json --output-version v1_6 < "$input" > "$output"
    docker run --rm -i --network none "$cli" validate --input-format json \
        --input-version v1_6 --fail-on-errors < "$output"
    jq -es '
        def inventory: [.components[] | [.type, .name, .version, .purl]] | sort;
        .[1].specVersion == "1.6" and (.[0] | inventory) == (.[1] | inventory)
    ' "$input" "$output" >/dev/null
done
