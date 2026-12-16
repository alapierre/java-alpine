ARG BASE_IMAGE=lapierre/alpine:3
FROM ${BASE_IMAGE}

LABEL maintainer="Adrian Lapierre <al@alapierre.io>"

ARG JAVA_VERSION
RUN apk upgrade --no-cache \
    && apk add --no-cache java-cacerts fontconfig ttf-dejavu libx11 \
        "openjdk11-jdk${JAVA_VERSION:+=$JAVA_VERSION}"

COPY run-java.sh wait-for.sh /

CMD ["sh"]
