FROM node:current-slim AS node
RUN npm install --global --no-fund --no-audit npm@latest

FROM oven/bun:latest AS bun
FROM python:3.14-slim-trixie

LABEL org.opencontainers.image.source="https://github.com/awsl-project/awsl-runtime-base" \
      org.opencontainers.image.description="Python, Node.js, Bun, FFmpeg and CJK fonts for script runners"

RUN apt-get update && apt-get upgrade -y --no-install-recommends \
    && apt-get install -y --no-install-recommends \
    bash ca-certificates curl file jq less perl ripgrep sqlite3 tree unzip xz-utils zip \
    ffmpeg fontconfig fonts-dejavu-core libseccomp2 libstdc++6 \
    && rm -rf /var/lib/apt/lists/* \
    && python -m pip install --no-cache-dir --upgrade --only-binary=:all: pip Pillow

COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/npm
COPY --from=bun /usr/local/bin/bun /usr/local/bin/bun
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx \
    && ln -s bun /usr/local/bin/bunx

ADD --chmod=644 --checksum=sha256:8a07213b51a7c5a61d7ce192728f21483cdbbcb9c74cedf461c57ab35a762d45 \
    https://github.com/lxgw/LxgwWenkaiGB-Lite/releases/download/v1.530/LXGWWenKaiGBLite-Regular.ttf /usr/local/share/fonts/
ADD --chmod=644 --checksum=sha256:15671215ab769fdc7162a045d56fd7d7e477c51b04e6b3c761d914d8fdd6cc44 \
    https://raw.githubusercontent.com/googlefonts/noto-emoji/v2026-09-24-unicode18_0/2D/fonts/NotoColorEmoji.ttf /usr/local/share/fonts/
ADD --chmod=644 --checksum=sha256:96b4e277f74412568e53ec799a1f3d1c839a23def5bba640af9243045756653e \
    https://raw.githubusercontent.com/lxgw/LxgwWenkaiGB-Lite/v1.530/OFL.txt /usr/local/share/doc/lxgw/OFL.txt
ADD --chmod=644 --checksum=sha256:500bb1ccf43df7bbb522112f9133a52b16e1c35e809632f5d8609b179152de5b \
    https://raw.githubusercontent.com/googlefonts/noto-emoji/v2026-09-24-unicode18_0/LICENSE /usr/local/share/doc/noto-emoji/OFL.txt
RUN fc-cache -f

USER 1000:1000
RUN --network=none --mount=type=bind,source=tests/smoke.sh,target=/smoke.sh \
    --mount=type=tmpfs,target=/tmp HOME=/tmp bash /smoke.sh
USER root
