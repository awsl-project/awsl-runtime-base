# awsl-runtime-base

面向 Linux 脚本任务的通用基础镜像，支持 AMD64 和 ARM64。默认运行 Python，不启动后台服务。镜像不包含业务代码、凭据或编译工具链。

| 用途 | 组件 |
| --- | --- |
| 脚本 | Python 3.14 和 pip、Node.js 24 和 npm/npx、Bun 1 和 bunx、Bash、Perl |
| 影音和文字 | FFmpeg、FFprobe、Fontconfig、霞鹜文楷 GB 轻便版、Noto Color Emoji、DejaVu |
| 常用工具 | curl、file、jq、less、ripgrep、SQLite、tree、unzip、xz、zip、libseccomp |

## 使用

```sh
docker run --rm ghcr.io/awsl-project/awsl-runtime-base:latest python -V
docker run --rm ghcr.io/awsl-project/awsl-runtime-base:latest bun -e 'console.log(Bun.version)'
```

## 构建和测试

```sh
docker build -t runtime:check .
docker run --rm -i --network none --read-only --tmpfs /tmp -u 1000:1000 -e HOME=/tmp runtime:check bash -s < tests/smoke.sh
```

拉取请求在两种架构上分别构建和测试。推送到 `main` 或在 `main` 手动运行 [Runtime image](https://github.com/awsl-project/awsl-runtime-base/actions/workflows/image.yml) 会将通过测试的镜像发布到 GHCR。两种架构都成功后才更新 `latest` 和完整提交 SHA 标签。手动重建可能更新上游依赖，需要精确复现时请使用镜像摘要。

仓库内的构建和测试代码采用 [MIT](LICENSE) 许可。镜像内各组件遵循各自的许可证。[霞鹜文楷](https://github.com/lxgw/LxgwWenkaiGB-Lite) 和 [Noto Color Emoji](https://github.com/googlefonts/noto-emoji) 的字体及许可文件在构建时校验 SHA-256，许可文件位于 `/usr/local/share/doc/`。
