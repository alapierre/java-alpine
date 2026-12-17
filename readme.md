# Java on Alpine Linux

The release workflow builds OpenJDK 11, 17, 21 and 25 for `linux/amd64` and
`linux/arm64`. Legacy Dockerfiles are outside the automated release process.

## Automated releases

Deploy [the Alpine workflow](https://github.com/alapierre/alpine/actions)
first. Wait for its first signed `lapierre/alpine:3` before testing or merging
the Java workflow. Java verifies the Alpine release signature, workflow identity
and channel before using the exact index digest, including in pull requests.

At 00:47, 06:47, 12:47 and 18:47 UTC the workflow checks the signed images
for newer APK packages on both architectures. A new base digest or source
revision rebuilds all JDKs. A package update rebuilds the affected JDKs only.
Each build resolves an exact `openjdkXX-jdk` revision from the stable APK index
and requires it on both platforms. CI does not read the local `.env` file.

Pushes to `master` and **Actions → Run workflow** on `master` force a rebuild. Choose one JDK or all four.
Pull requests build and scan only. Scheduled checks require an existing
signed release. After a failed first deployment, fix the error and manually
run the workflow on `master`. Monitor the last successful run. GitHub may
[disable schedules in inactive public repositories](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule).

## Setup

- Enable GitHub Actions and allow the pinned GitHub, Docker and Sigstore actions.
- Set repository Actions secrets `DOCKER_USERNAME` and `DOCKER_PASSWORD`.
  Use a [Docker Hub access token](https://docs.docker.com/security/access-tokens/)
  with read and write access, preferably dedicated to CI. Docker Hub images
  must be publicly readable for the unprivileged update checks.
- Keep `DT_API_KEY` for Dependency-Track. After promotion, the workflow
  uploads CycloneDX reports under `java-alpine:<jdk>` and
  `java-alpine:<jdk>-arm64`, using the full release tag as the project version.
  The separate `dependency-track` job converts copies of the reports to
  CycloneDX 1.6 for Dependency-Track 4.13.6, validates the schema and checks
  that component names, types, versions and PURLs match the original SBOMs.
  A successful upload means the server accepted the report for processing.
  If it fails, retry the failed job while the reports are available. This
  leaves the published images, GitHub releases and original SBOMs intact.
- Protect `master` and review workflow and script changes. The publish job
  gets a GitHub OIDC token and signs through public Sigstore. No private
  signing key or Sigstore account is required. Signing records are public.
- Optionally configure [Docker Hub tag immutability](https://docs.docker.com/docker-hub/repos/manage/hub-images/immutable-tags/)
  for `^[0-9][0-9a-z._-]*-b[0-9]+\.[0-9]+$` only. Keep the aliases mutable.

## GitHub Releases

Each promoted JDK gets its own [release](https://github.com/alapierre/java-alpine/releases).
Parallel JDK builds do not compete for GitHub's Latest label. A failure in a
different channel or a later Dependency-Track upload does not block the release
of an image that was already promoted.

The release uses the full Docker image tag and targets the exact build commit.
The release reason records what triggered the build for this channel.
For APK updates it lists up to five available upgrades on the first platform
with updates. A base or source change triggers a build before the APK check.
The notes also include the image and base digests, verification commands, scan
summary and links to the source and build. Assets include the OCI index and
per-platform CycloneDX SBOMs and Trivy JSON reports.

Only the GitHub release job gets `contents: write` through the built-in
`GITHUB_TOKEN`. Allow it to create version tags if repository rules restrict
tag creation. The automated Git tag has no personal GPG signature. Use Cosign
to verify the image. If release creation fails, rerun the failed release job
while the reports are still available. A matching draft can be completed.
A published release is left unchanged.

## Release checks and verification

Buildx exports an OCI archive with provenance. The workflow tests each
platform and saves a Trivy JSON report and CycloneDX SBOM as Actions
artifacts. A missing OS scan, scanner error, any CRITICAL finding or a
HIGH finding with an available fix prevents promotion. All selected builds
must pass before publishing starts.

The release job copies the tested index without rebuilding it, checks the
digest, signs the digest with Cosign and verifies the signature before
updating the major JDK alias. The release tag ends in `-b<run-id>.<attempt>`.
Use Actions for releases. Legacy Makefile push targets bypass these checks.

Optional verification with Cosign and Docker Buildx:

```bash
image=lapierre/java-alpine
digest=$(docker buildx imagetools inspect "$image:21" --format '{{.Manifest.Digest}}')
cosign verify --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/alapierre/java-alpine/.github/workflows/release.yaml@refs/heads/master \
  -a channel=21 "$image@$digest"
```

Use the verified digest in downstream builds. Pulling a tag alone does not
verify the signature or prevent replay of a previously signed image.

## Legacy examples

### JDK 8

`amd64` `arm/v7` (interpreter mode IceTee Java implementation) and `arm64`

Multi arch Docker image, with useful entrypoint script `run-java.sh`, `wait-for.sh` and memory calculator to calculate Java memory 
options in container environment 

Sample Dockerfile 

```dockerfile
FROM lapierre/java-alpine:8

EXPOSE 8080
ARG JAR_FILE
ADD ${JAR_FILE} app.jar

RUN addgroup -g 10001 -S app && adduser -u 10001 -S -G app app

USER app

ENTRYPOINT ["/run-java.sh",  "/app.jar"]
```

Environment variables used by `run-java.sh`:

- `JAVA_OPTS` JVM options to pass to java. Setting JAVA_OPTS disable memory calculator
- `CONTAINER_MAX_MEMORY` if is set it will be not calculated from CGroups. If CGroups limit is not set, default value is 1024M

### JDK 11

`amd64` and `arm64`

### JDK 14

`amd64` and `arm64`

### JDK 15

`amd64` and `arm64`

### JDK 16 (AdoptOpenJDK)

Only `amd64`

## Java Build Pack memory calculator licence

The Java Buildpack Memory Calculator is Open Source software created by CloudFoundry Foundation, released under the Apache 2.0 license.

https://github.com/cloudfoundry/java-buildpack-memory-calculator

## `wait-for.sh` licence

MIT Licensed originally from: https://github.com/mrako/wait-for

## OpenJdk licence

This project is licenced on Apache 2.0 but OpenJDK licence is
GNU General Public License, version 2, with the Classpath Exception

https://openjdk.java.net/legal/gplv2+ce.html
.
