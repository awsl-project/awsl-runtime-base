FROM node:24-slim AS node
FROM oven/bun:1 AS bun
FROM python:3.14-slim-trixie

LABEL org.opencontainers.image.source="https://github.com/awsl-project/awsl-runtime-base" \
      org.opencontainers.image.description="Python, Node.js, Bun, FFmpeg and CJK fonts for script runners"

RUN apt-get update && apt-get install -y --no-install-recommends \
    bash ca-certificates curl file jq less perl ripgrep sqlite3 tree unzip xz-utils zip \
    ffmpeg fontconfig fonts-dejavu-core libseccomp2 libstdc++6 \
    && rm -rf /var/lib/apt/lists/*

COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/npm
COPY --from=bun /usr/local/bin/bun /usr/local/bin/bun
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx \
    && ln -s bun /usr/local/bin/bunx

ADD --chmod=644 --checksum=sha256:1675c708cce181871d9a8adc987f35a0cabc6ff980685cd99f05d2655ea08c4c \
    https://github.com/lxgw/LxgwWenkaiGB-Lite/releases/download/v1.522/LXGWWenKaiGBLite-Regular.ttf /usr/local/share/fonts/
ADD --chmod=644 --checksum=sha256:72a635cb3d2f3524c51620cdde406b217204e8a6a06c6a096ff8ed4b5fd6e27b \
    https://raw.githubusercontent.com/googlefonts/noto-emoji/v2.051/fonts/NotoColorEmoji.ttf /usr/local/share/fonts/
ADD --chmod=644 --checksum=sha256:29d3f132ca96e7fd7005d1536238667bf12b26a20c807c885a74c4ec03029949 \
    https://raw.githubusercontent.com/lxgw/LxgwWenkaiGB-Lite/v1.522/OFL.txt /usr/local/share/doc/lxgw/OFL.txt
ADD --chmod=644 --checksum=sha256:500bb1ccf43df7bbb522112f9133a52b16e1c35e809632f5d8609b179152de5b \
    https://raw.githubusercontent.com/googlefonts/noto-emoji/v2.051/LICENSE /usr/local/share/doc/noto-emoji/OFL.txt
RUN fc-cache -f
