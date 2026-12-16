#!/usr/bin/env bash
set -euo pipefail

mkdir -p candidate reports
# Resolve an exact revision from APK's signature-checked community index.
# The same package version must install on both architectures.
package="openjdk$CHANNEL-jdk"
version=$(docker run --rm "$BASE" sh -ec '
    apk update >/dev/null
    apk list --available "$1"
' sh "$package" | awk -v p="$package-" 'index($1,p)==1 {print substr($1,length(p)+1)}')
[[ $version =~ ^$CHANNEL\.[0-9._a-z]+-r[0-9]+$ ]]
echo "Building $package=$version"

docker buildx build --pull --no-cache --platform "$PLATFORMS" \
    --build-arg "BASE_IMAGE=$BASE" \
    --build-arg "JAVA_VERSION=$version" \
    --annotation "index:org.opencontainers.image.base.digest=${BASE##*@}" \
    --annotation "index:org.opencontainers.image.revision=$GITHUB_SHA" \
    --annotation "index:org.opencontainers.image.source=$GITHUB_SERVER_URL/$GITHUB_REPOSITORY" \
    --provenance=mode=max --output type=oci,dest=candidate/image.tar "jdk-$CHANNEL"

skopeo inspect --raw oci-archive:candidate/image.tar > reports/index.json
sha256sum reports/index.json | cut -d' ' -f1 > candidate/digest
alpine=
for platform in ${PLATFORMS//,/ }; do
    arch=${platform#linux/}
    variant=()
    if [[ $arch == */* ]]; then variant=(--override-variant "${arch#*/}"); fi
    name=${arch//\//-}
    image="local/check:$name"
    archive="$RUNNER_TEMP/$name.tar"
    skopeo --override-os linux --override-arch "${arch%/*}" "${variant[@]}" copy \
        oci-archive:candidate/image.tar "docker-archive:$archive:$image"
    docker load --input "$archive"
    [[ $(docker image inspect "$image" --format '{{.Architecture}}') == "${arch%/*}" ]]
    release=$(docker run --rm --network none --platform "$platform" "$image" cat /etc/alpine-release)
    [[ $release =~ ^3\.25\.[0-9]+$ && ${alpine:-$release} == "$release" ]]
    alpine=$release
    docker run --rm --network none --platform "$platform" "$image" sh -ec '
        apk info -v | grep -Fx "$1-$2"
        java -version
        javac -version | grep -E "^javac $3\\."
        test -x /wait-for.sh
        if [ "$3" = 11 ]; then
            test -x /run-java.sh
        else
            for alias in Entrust_Root_G2 Entrust_L1K; do
                keytool -list -cacerts -storepass changeit -alias "$alias" >/dev/null
            done
        fi
    ' sh "$package" "$version" "$CHANNEL"

    bash .github/scripts/scan.sh "$archive" "$name"
done

echo "$version-a$alpine-b$GITHUB_RUN_ID.$GITHUB_RUN_ATTEMPT" > candidate/tag
cp candidate/{digest,tag} reports/
