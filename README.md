# AWSL runtime images

[![Build](https://github.com/awsl-project/awsl-runtime-base/actions/workflows/image.yml/badge.svg)](https://github.com/awsl-project/awsl-runtime-base/actions/workflows/image.yml)

GitHub Actions publishes two Linux images for amd64 and arm64.

| Image | Purpose |
| --- | --- |
| `ghcr.io/awsl-project/awsl-runtime-base:latest` | Python 3.14, Pillow, FFmpeg, FFprobe, CJK fonts, MCP dependencies and isolated pi-env runners |
| `ghcr.io/awsl-project/awsl-lightpanda:latest` | Lightpanda MCP over a private Unix socket with per-workspace browser processes and Cookie files |

The runtime defaults to Python. It includes Bash for launching commands. JavaScript runtimes and GPU drivers are omitted. The browser uses its own JavaScript engine.

```sh
IMAGE=ghcr.io/awsl-project/awsl-runtime-base:latest
docker run --rm --network none --read-only "$IMAGE" python -B -c 'from PIL import Image; print(Image.__version__)'
docker run --rm --network none --read-only "$IMAGE" ffmpeg -version
```

## Runtime modes

Use separate containers for each role. Run adapters as an unprivileged user with their own credentials. Run the following listeners as UID 0, GID 1001 with a read-only root, networking disabled and only SYS_CHROOT, SETUID and SETGID. Give each listener a private writable `/ipc` directory. Only trusted clients should have access.

- `python -BI /runner.py` serves up to eight workspaces. Mount one directory per `/jails/N/workspaces/KEY` with N from 1 through 8. Provide a group-writable tmpfs at `/jails/N/tmp` and null and urandom devices under `/jails/N/dev`. The listener changes root and drops privileges per connection. Runtime files are shared through read-only hard links. Fonts are in `/usr/local/share/fonts`.
- `python -BI /lite.py` serves a single workspace. Set RUNNER_NAME, mount `/jail/workspace` and provide a writable tmpfs at `/jail/tmp`. The isolated root contains pi-env without a shell or Python. Restrict the agent to file operations.

## Browser

Mount private `/ipc` and `/cookies` directories owned by UID 1000 with mode 0700.
Set BROWSER_TOOLS to a comma-separated allowlist, CONCURRENCY to 2, IDLE_SECONDS to 120 and PROXY_CIDRS to an empty string unless a trusted DNS proxy requires exceptions. Provide a writable temporary directory. Protect persisted Cookie files like credentials.

## Build and release

```sh
docker build --target runtime -t runtime:check .
docker build --target lightpanda -t lightpanda:check .
```

Pull requests build and test both images on native amd64 and arm64 runners. Pushes to main and manual builds on main publish the multi-platform tags after both jobs succeed. Inspect the `org.opencontainers.image.revision` label to identify the source commit. Pin a digest for reproducible deployments.

The runtime smoke test runs offline as a non-root user and checks Python, fonts, video rendering and the absence of compilers and JavaScript runtimes. The build also checks that the isolated roots share files and that Python and FFmpeg work inside them.

## Licensing

The build and test files use the [MIT License](LICENSE). Bundled software and fonts retain their respective licenses.

The build verifies SHA-256 checksums for [LXGW WenKai GB Lite](https://github.com/lxgw/LxgwWenkaiGB-Lite), [Noto Color Emoji](https://github.com/googlefonts/noto-emoji), and their license files. The image includes both font licenses under `/usr/local/share/doc/`.
