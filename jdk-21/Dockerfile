ARG BASE_IMAGE=lapierre/alpine:3
FROM ${BASE_IMAGE}

LABEL maintainer="Adrian Lapierre <al@alapierre.io>"

ARG JAVA_VERSION
RUN apk upgrade --no-cache \
    && apk add --no-cache java-cacerts fontconfig ttf-dejavu libx11 \
        "openjdk21-jdk${JAVA_VERSION:+=$JAVA_VERSION}"

COPY ssl ./

RUN keytool -importcert -alias Entrust_Root_G2 -file Entrust_Root_Certification_Authority_G2.cer -storepass changeit -cacerts -noprompt && \
    keytool -importcert -alias Entrust_L1K -file Entrust_Certification_Authority_L1K.cer -storepass changeit -cacerts -noprompt

COPY wait-for.sh /

CMD ["sh"]
