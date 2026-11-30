## Java base on security patched official alpine image with varius Open JDK installed on it and no security vulnerabilities 
 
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

## Trivi scan


```
trivy image lapierre/java-alpine:21
2026-11-30T08:31:33+01:00	INFO	[vuln] Vulnerability scanning is enabled
2026-11-30T08:31:33+01:00	INFO	[secret] Secret scanning is enabled
2026-11-30T08:31:33+01:00	INFO	[secret] If your scanning is slow, please try '--scanners vuln' to disable secret scanning
2026-11-30T08:31:33+01:00	INFO	[secret] Please see https://trivy.dev/docs/v0.76/guide/scanner/secret#recommendation for faster secret detection
2026-11-30T08:31:36+01:00	INFO	[javadb] Downloading Java DB...
2026-11-30T08:31:36+01:00	INFO	[javadb] Downloading artifact...	repo="mirror.gcr.io/aquasec/trivy-java-db:1"
961.68 MiB / 961.68 MiB [------------------------------------------------------------------------------------------------------------------------------------------------------] 100.00% 28.21 MiB p/s 34s
2026-11-30T08:32:11+01:00	INFO	[javadb] Artifact successfully downloaded	repo="mirror.gcr.io/aquasec/trivy-java-db:1"
2026-11-30T08:32:11+01:00	INFO	[javadb] Java DB is cached for 3 days. If you want to update the database more frequently, "trivy clean --java-db" command clears the DB cache.
2026-11-30T08:32:11+01:00	INFO	Detected OS	family="alpine" version="3.24.4"
2026-11-30T08:32:11+01:00	INFO	[alpine] Detecting vulnerabilities...	os_version="3.24" repository="3.24" pkg_num=51
2026-11-30T08:32:11+01:00	INFO	Number of language-specific files	num=0

Report Summary

┌─────────────────────────────────────────┬────────┬─────────────────┬─────────┐
│                 Target                  │  Type  │ Vulnerabilities │ Secrets │
├─────────────────────────────────────────┼────────┼─────────────────┼─────────┤
│ lapierre/java-alpine:21 (alpine 3.24.4) │ alpine │        0        │    -    │
└─────────────────────────────────────────┴────────┴─────────────────┴─────────┘
Legend:
- '-': Not scanned
- '0': Clean (no security findings detected)
```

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
