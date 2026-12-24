FROM ubuntu:26.04 AS base

# Import only the CA bundle to bootstrap HTTPS for Ubuntu APT.
COPY --from=buildpack-deps:trixie-curl \
    /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt

RUN sed -i '/^URIs:/s|http://|https://|g' /etc/apt/sources.list.d/ubuntu.sources \
    && ca_bundle=/etc/ssl/certs/ca-certificates.crt \
    && test -s "$ca_bundle" \
    && apt-get -o Acquire::https::CAInfo="$ca_bundle" --error-on=any update \
    && apt-get -o Acquire::https::CAInfo="$ca_bundle" install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*
    
FROM base AS builder

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        git \
        patch \
        dos2unix \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

COPY vlmcsd/ ./
COPY patches/kms-dangling-pointer.patch /tmp/
RUN dos2unix src/kms.c \
    && patch -p1 < /tmp/kms-dangling-pointer.patch

RUN make


FROM base

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
    && rm -rf /var/lib/apt/lists/*

COPY --from=builder /build/bin/vlmcsd /usr/local/bin/vlmcsd

RUN test -x /usr/local/bin/vlmcsd && ldd /usr/local/bin/vlmcsd > /tmp/libs && ! grep -q "not found" /tmp/libs && rm /tmp/libs

EXPOSE 1688/tcp

ENTRYPOINT ["/usr/local/bin/vlmcsd"]
CMD ["-D", "-e"]
