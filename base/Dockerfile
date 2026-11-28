# The build container's base: Debian with a pinned Typst (the PDFs), Ghostscript (the black-only
# cover and the toner report), poppler (the visual diff) and CA certificates (the link check),
# published as ghcr.io/sadbox/know-your-systems-base by .github/workflows/base.yaml under a tag
# made from this file (base/tag). ./kys finds it by that tag, so everyday builds, deploys and
# checks pull it from GHCR and never touch snapshot.debian.org; only a change here does (./kys
# builds it until base.yaml publishes it).
#
# Typst is the one static binary from its own image, pinned by version and digest (Dependabot
# moves both). It sets every page from the fonts in assets/fonts alone, so its version is the
# only thing a page's layout depends on.
FROM ghcr.io/typst/typst:0.15.1@sha256:032e292249bcd378480cc7c142cfa324b63ef8aadeb88d7e7230320c4c9c422f AS typst

# The Debian packages are pinned three ways so a rebuild gets the same tools: the base image by
# digest, the package lists by a snapshot.debian.org date (nothing comes from the live archive),
# and each package by version. To update: move SNAPSHOT to a later date and GHOSTSCRIPT, POPPLER
# and CA_CERTIFICATES to the versions on it (Dependabot moves the image digest).
FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
ARG SNAPSHOT=20261126T000000Z
# gs: rewrites the cover in plain grey (black toner only) and measures every side's toner.
ARG GHOSTSCRIPT=10.05.1~dfsg-1+deb13u3
# pdftoppm, for the visual diff (-diff).
ARG POPPLER=25.03.0-5+deb13u4
# CA certificates, for the link check (-links).
ARG CA_CERTIFICATES=20250419+deb13u1
# Only the snapshot's lists, over http: apt checks every list and package
# against Debian's signing keys, and the slim image has no CA certificates
# for https until this step installs them. A snapshot's Release files expire (Valid-Until); its content
# doesn't, so that check is off.
RUN printf 'Types: deb\nURIs: http://snapshot.debian.org/archive/debian/%s\nSuites: trixie trixie-updates\nComponents: main\nSigned-By: /usr/share/keyrings/debian-archive-keyring.gpg\n\nTypes: deb\nURIs: http://snapshot.debian.org/archive/debian-security/%s\nSuites: trixie-security\nComponents: main\nSigned-By: /usr/share/keyrings/debian-archive-keyring.gpg\n' "$SNAPSHOT" "$SNAPSHOT" > /etc/apt/sources.list.d/debian.sources \
 && apt-get -o Acquire::Check-Valid-Until=false update \
 && apt-get install --yes --no-install-recommends "ghostscript=$GHOSTSCRIPT" "poppler-utils=$POPPLER" "ca-certificates=$CA_CERTIFICATES" \
 && rm -rf /var/lib/apt/lists/*
COPY --from=typst /bin/typst /usr/local/bin/typst
LABEL org.opencontainers.image.source="https://github.com/sadbox/know-your-systems" \
      org.opencontainers.image.description="Debian with a pinned Typst, Ghostscript, poppler and CA certificates: the Know Your Systems build container's base"
