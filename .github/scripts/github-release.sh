#!/usr/bin/env bash
set -euo pipefail

tag=$(cat reports/tag)
digest="sha256:$(cat reports/digest)"
# Bind the downloaded reports to the index promoted by this matrix job.
[[ $tag =~ ^[0-9][0-9a-z._-]+-b[0-9]+\.[0-9]+$ && $tag == "$CHANNEL."*"-b$GITHUB_RUN_ID."* ]]
[[ $PUBLISHED == "$tag@$digest" ]]
[[ $(sha256sum reports/index.json) == "${digest#sha256:}  reports/index.json" ]]
jq -e --arg sha "$GITHUB_SHA" '.annotations["org.opencontainers.image.revision"] == $sha' reports/index.json >/dev/null
base=$(jq -er '.annotations["org.opencontainers.image.base.digest"]' reports/index.json)
[[ $base =~ ^sha256:[0-9a-f]{64}$ ]]

version=${tag%-b*}
title="OpenJDK ${version%-a*} on Alpine ${version##*-a} (build #$GITHUB_RUN_NUMBER)"
base_image=lapierre/alpine
latest=false
repo="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY"
notes="$RUNNER_TEMP/release.md"
cat > "$notes" <<EOF
- **Release reason** ${RELEASE_REASON:?Missing release reason from plan}
- **Image** [\`$IMAGE:$tag\`](https://hub.docker.com/r/$IMAGE/tags?name=$tag)
- **Aliases at publication** \`$IMAGE:$CHANNEL\`
- **Base image** \`$base_image@$base\`

[Source commit](${repo}/commit/$GITHUB_SHA) · [Workflow run](${repo}/actions/runs/$GITHUB_RUN_ID)

### Verify and pull by digest

\`\`\`bash
image="$IMAGE@$digest"
cosign verify --certificate-oidc-issuer https://token.actions.githubusercontent.com \\
  --certificate-identity $repo/.github/workflows/release.yaml@refs/heads/master \\
  -a channel=$CHANNEL "\$image" && docker pull "\$image"
\`\`\`

### Trivy scan at build time

| Platform | OS packages | Critical | High | Medium | Low | Unknown |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
EOF

assets=(reports/index.json)
for platform in ${PLATFORMS//,/ }; do
    arch=${platform#linux/}
    prefix=reports/${arch//\//-}
    jq -er --arg platform "$platform" '
        [.Results[].Vulnerabilities[]?] as $v |
        ([.Results[] | select(.Type == "alpine") | .Packages[]] | length) as $packages |
        [$platform, $packages, (["CRITICAL","HIGH","MEDIUM","LOW","UNKNOWN"][] as $s |
            [$v[] | select(.Severity == $s)] | length)] |
        "| " + join(" | ") + " |"
    ' "$prefix.json" >> "$notes"
    jq -e '.bomFormat == "CycloneDX"' "$prefix.cdx.json" >/dev/null
    assets+=("$prefix.json" "$prefix.cdx.json")
done
printf '\nDownload the OCI index and the Trivy report and CycloneDX SBOM for each platform below.\n' >> "$notes"

# Never reuse a pre-existing Git tag pointing to a different commit.
refs=$(gh api "repos/$GITHUB_REPOSITORY/git/matching-refs/tags/$tag")
jq -e --arg ref "refs/tags/$tag" --arg sha "$GITHUB_SHA" '
    all(.[] | select(.ref == $ref); .object.type == "commit" and .object.sha == $sha)
' <<< "$refs" >/dev/null

if existing=$(gh release view "$tag" --json isDraft,body,targetCommitish); then
    # A retry may find a finished release or a draft left by a failed upload.
    jq -e --arg sha "$GITHUB_SHA" --arg digest "$digest" '
        .targetCommitish == $sha and (.body | contains($digest))
    ' <<< "$existing" >/dev/null
    if jq -e '.isDraft' <<< "$existing" >/dev/null; then
        gh release upload "$tag" "${assets[@]}" --clobber
        gh release edit "$tag" --draft=false --latest="$latest"
    fi
else
    gh release create "$tag" --target "$GITHUB_SHA" --title "$title" \
        --notes-file "$notes" --latest="$latest" "${assets[@]}"
fi
echo "[GitHub release $tag]($repo/releases/tag/$tag)" >> "$GITHUB_STEP_SUMMARY"
