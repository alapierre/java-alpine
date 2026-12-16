#!/usr/bin/env bash
set -euo pipefail
archive=$1
name=$2
scanner=aquasec/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36
trivy() {
    docker run --rm -v "$archive:/image.tar:ro" -v "$PWD/reports:/reports" \
        -v trivy-cache:/root/.cache/trivy "$scanner" "$@"
}
trivy image --no-progress --input /image.tar --scanners vuln --list-all-pkgs \
    --format json --output "/reports/$name.json"
trivy convert --format cyclonedx --output "/reports/$name.cdx.json" "/reports/$name.json"

# Fail on missing OS scan, any CRITICAL, or a HIGH with an available fix.
jq -e '
    .Metadata.OS.Family == "alpine" and
    any(.Results[]; .Type == "alpine" and (.Packages | length > 0))
' "reports/$name.json" >/dev/null
jq -e '
    [.Results[].Vulnerabilities[]? |
        select(.Severity == "CRITICAL" or
            (.Severity == "HIGH" and (.FixedVersion // "") != "")) |
        {VulnerabilityID, PkgName, Severity, FixedVersion}]
    | if length > 0 then error(tostring) else true end
' "reports/$name.json" >/dev/null
