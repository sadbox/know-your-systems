# The one image the workbook is built with: the generator, Typst (sets
# the pages) and Ghostscript (measures the toner each side takes, and draws
# the pages for the visual diff). It is published as ghcr.io/sadbox/know-your-systems
# (.github/workflows/image.yaml), and ./workbook runs it on a checkout: the pages,
# fonts and artwork are read from the checkout, never from the image.
#
#   docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/work" ghcr.io/sadbox/know-your-systems site

# Go: builds the generator. go.yml runs the Go checks in the `test` target.
FROM golang:1.27.4@sha256:5f1b98fa02fe396ebce2a0227a0e08309e11792915b9dd2e1f71053d7e7e6666 AS build
WORKDIR /src
COPY go.mod ./
COPY *.go ./
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /workbook .

FROM build AS test
# The tests read the pages and the website's templates themselves.
COPY pages ./pages
COPY shared ./shared
COPY templates ./templates

# Typst is the one static binary from its own image, pinned by version and
# digest (Dependabot moves both). It sets every page from the fonts in
# assets/fonts alone, so its version is the only thing a page's layout
# depends on.
FROM ghcr.io/typst/typst:0.15.1@sha256:032e292249bcd378480cc7c142cfa324b63ef8aadeb88d7e7230320c4c9c422f AS typst

FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
# gs (the toner report, the black-only check on the cover, and the pictures
# for the visual diff) and CA certificates (the link check), at whatever
# version Debian has when the image is built. Neither moves type on a page,
# so they are not pinned: a pinned version disappears from Debian's archive
# the day it is replaced.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install --yes --no-install-recommends ghostscript ca-certificates \
 && rm -rf /var/lib/apt/lists/*
COPY --from=typst /bin/typst /usr/local/bin/typst
COPY --from=build /workbook /usr/local/bin/workbook
LABEL org.opencontainers.image.source="https://github.com/sadbox/know-your-systems" \
      org.opencontainers.image.description="Builds the Know Your Systems workbook: the generator with Typst and Ghostscript"
# The checkout is mounted at /work and the PDFs and site are written back
# into it, so ./workbook runs the container as the checkout's owner (--user).
# Typst and Ghostscript get a writable home whoever that is.
ENV HOME=/tmp
USER 65532:65532
WORKDIR /work
ENTRYPOINT ["/usr/local/bin/workbook"]
