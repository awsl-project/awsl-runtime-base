# awsl-runtime-base

[![Runtime image](https://github.com/awsl-project/awsl-runtime-base/actions/workflows/image.yml/badge.svg)](https://github.com/awsl-project/awsl-runtime-base/actions/workflows/image.yml)

A Debian-based image for running Python, JavaScript, TypeScript, and shell scripts on Linux. Use it for automation, data processing, or rendering media with Chinese text.

- **Platforms** — `linux/amd64` and `linux/arm64`
- **Registry** — [`ghcr.io/awsl-project/awsl-runtime-base`](https://github.com/awsl-project/awsl-runtime-base/pkgs/container/awsl-runtime-base)
- **Default command** — `python3`

The image starts no background services. It ships without application code, credentials, or compiler toolchains. The caller controls networking, filesystem access, and resource limits.

## Quick start

```sh
IMAGE=ghcr.io/awsl-project/awsl-runtime-base:latest
docker pull "$IMAGE"
docker run --rm "$IMAGE" python -V
docker run --rm "$IMAGE" node -p 'process.version'
docker run --rm "$IMAGE" bun -e 'console.log(Bun.version)'
```

Run a local TypeScript file with read-only access to the current directory and no network access.

```sh
docker run --rm --network none -v "$PWD:/work:ro" -w /work "$IMAGE" bun script.ts
```

## Included tools

| Category | Components |
| --- | --- |
| Python | Python 3.14, pip |
| JavaScript and TypeScript | Node.js Current, npm, npx, Bun stable, bunx |
| Shell and scripting | Bash, Perl |
| Text and data | jq, ripgrep (`rg`), SQLite (`sqlite3`), less |
| Files and archives | file, tree, zip, unzip, xz |
| Media | FFmpeg, FFprobe, Fontconfig |
| Fonts | LXGW WenKai GB Lite, Noto Color Emoji, DejaVu |
| System | curl, CA certificates, libseccomp |

## Build and test locally

```sh
docker build --pull --no-cache -t runtime:check .
docker run --rm -i --network none --read-only --tmpfs /tmp \
  -u 1000:1000 -e HOME=/tmp runtime:check bash -s < tests/smoke.sh
```

The smoke test runs as a non-root user. It checks the runtimes, verifies font selection, and renders a video frame with Chinese text. It also checks that common compilers are absent.

## Releases

1. Pull requests build and test the image on native AMD64 and ARM64 runners.
2. A push to `main` or a manual [workflow run](https://github.com/awsl-project/awsl-runtime-base/actions/workflows/image.yml) on `main` uploads each architecture to GHCR by digest, without creating architecture-specific tags. Each runner tests its uploaded image by digest.
3. Once both tests pass, the workflow publishes a multi-platform image under `latest` and the full Git commit SHA.

Each release pulls fresh base images, stays on Python 3.14, and updates pip, npm, and the Debian stable packages. Font versions and checksums are updated together in the Dockerfile.

Use `latest` for the most recent successful release. Use a digest (`@sha256:…`) for reproducible deployments. Rebuilding the same commit can pick up upstream updates.

## Licensing

The build and test files use the [MIT License](LICENSE). Bundled software and fonts retain their respective licenses.

The build verifies SHA-256 checksums for [LXGW WenKai GB Lite](https://github.com/lxgw/LxgwWenkaiGB-Lite), [Noto Color Emoji](https://github.com/googlefonts/noto-emoji), and their license files. The image includes both font licenses under `/usr/local/share/doc/`.
