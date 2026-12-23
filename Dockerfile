FROM lightpanda/browser:latest AS browser
FROM python:3.12-slim AS lightpanda
LABEL org.opencontainers.image.source="https://github.com/awsl-project/awsl-runtime-base"
COPY --from=browser /usr/bin/lightpanda /usr/local/bin/lightpanda
COPY browser.py /browser.py
RUN lightpanda version && python -m py_compile /browser.py
USER 1000:1001
CMD ["python", "-IBu", "/browser.py"]

FROM ghcr.io/awsl-project/awsl-pi-bot:latest AS agent
FROM python:3.14-slim-trixie AS base
RUN apt-get update && apt-get install -y --no-install-recommends \
    bash ca-certificates fontconfig fonts-dejavu-core libseccomp2 libstdc++6 \
    && rm -rf /var/lib/apt/lists/*

FROM base AS media
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg \
    && mkdir -p /media/lib \
    && ldd /usr/bin/ffmpeg /usr/bin/ffprobe | awk '$2 == "=>" && $3 ~ /^\// {print $3}' | sort -u > /media/libs

FROM base AS wheels
ARG TARGETARCH
COPY requirements.txt /requirements.txt
RUN mkdir /wheels && if [ "$TARGETARCH" = arm64 ]; then \
      apt-get update && apt-get install -y --no-install-recommends g++ cmake ninja-build \
      && pip wheel --no-cache-dir --no-deps -w /wheels "$(grep '^aiotieba==' /requirements.txt)"; \
    fi

FROM base AS packed
COPY --from=media /usr/bin/ffmpeg /usr/bin/ffprobe /usr/bin/
RUN --mount=from=media,target=/source \
    set -eu; while read -r file; do \
      if [ ! -e "$file" ]; then mkdir -p "${file%/*}"; chroot /source cat "$file" > "$file"; fi; \
    done < /source/media/libs; \
    cp -an /source/usr/share/doc/. /usr/share/doc/; ldconfig
ADD --chmod=644 --checksum=sha256:8a07213b51a7c5a61d7ce192728f21483cdbbcb9c74cedf461c57ab35a762d45 \
    https://github.com/lxgw/LxgwWenkaiGB-Lite/releases/download/v1.530/LXGWWenKaiGBLite-Regular.ttf /usr/local/share/fonts/
ADD --chmod=644 --checksum=sha256:15671215ab769fdc7162a045d56fd7d7e477c51b04e6b3c761d914d8fdd6cc44 \
    https://raw.githubusercontent.com/googlefonts/noto-emoji/v2026-09-24-unicode18_0/2D/fonts/NotoColorEmoji.ttf /usr/local/share/fonts/
ADD --chmod=644 --checksum=sha256:96b4e277f74412568e53ec799a1f3d1c839a23def5bba640af9243045756653e \
    https://raw.githubusercontent.com/lxgw/LxgwWenkaiGB-Lite/v1.530/OFL.txt /usr/local/share/doc/lxgw/OFL.txt
ADD --chmod=644 --checksum=sha256:500bb1ccf43df7bbb522112f9133a52b16e1c35e809632f5d8609b179152de5b \
    https://raw.githubusercontent.com/googlefonts/noto-emoji/v2026-09-24-unicode18_0/LICENSE /usr/local/share/doc/noto-emoji/OFL.txt
RUN fc-cache -f && pip install --no-cache-dir --no-compile --only-binary=:all: 'Pillow>=12,<13'
COPY --from=agent /opt/runner /jail/runner
ARG SLOTS=8
RUN set -eu; mkdir -p /jails/1/etc; \
    cp -al /usr /jail/runner /jails/1/; \
    cp -a /etc/alternatives /etc/fonts /etc/ld.so.cache /jails/1/etc/; \
    for name in bin lib lib64; do ln -s "usr/$name" "/jails/1/$name"; done; \
    for slot in $(seq 2 "$SLOTS"); do cp -al /jails/1 "/jails/$slot"; done
RUN --mount=from=wheels,source=/wheels,target=/wheels \
    --mount=type=bind,source=requirements.txt,target=/requirements.txt \
    pip install --disable-pip-version-check --only-binary=:all: --find-links=/wheels \
      --no-cache-dir --no-compile -r /requirements.txt
COPY runner.py lite.py /

FROM scratch AS runtime
COPY --from=packed / /
LABEL org.opencontainers.image.source="https://github.com/awsl-project/awsl-runtime-base" \
      org.opencontainers.image.description="Python, FFmpeg, CJK fonts, MCP and isolated pi-env runners"
ENV LANG=C.UTF-8 PATH=/usr/local/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin
RUN test /usr/bin/bash -ef /jails/8/usr/bin/bash && test -x /jail/runner/pi-env \
    && test ! -e /jail/usr && chroot /jails/1 python -B -c 'from PIL import ImageFont' \
    && chroot /jails/8 ffmpeg -version >/dev/null
USER 1000:1000
RUN --network=none --mount=type=bind,source=tests/smoke.sh,target=/smoke.sh \
    --mount=type=tmpfs,target=/tmp HOME=/tmp bash /smoke.sh
USER root
CMD ["python3"]
