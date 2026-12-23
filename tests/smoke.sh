#!/usr/bin/env bash
set -euo pipefail

python -c 'import ctypes, sys; ctypes.CDLL("libseccomp.so.2"); print(sys.version); assert sys.version_info[:2] == (3, 14)'
python -m pip --version
python - <<'PY'
from PIL import Image, ImageDraw, ImageFont

image = Image.new("RGB", (120, 60))
font = ImageFont.truetype("/usr/local/share/fonts/LXGWWenKaiGBLite-Regular.ttf", 32)
ImageDraw.Draw(image).text((0, 0), "中文", font=font, fill="white")
image.save("/tmp/pillow.png")
assert Image.open("/tmp/pillow.png").getbbox()
PY
python -B -c 'import aiotieba, mcp, websockets, httpx, uvicorn, PIL'
LIGHTPANDA_DISABLE_TELEMETRY=true lightpanda version
python -B -c 'import ast, pathlib; [ast.parse(pathlib.Path(p).read_text()) for p in ("/browser.py", "/runner.py")]'
for cmd in bash ffmpeg ffprobe; do
    command -v "$cmd"
done
for compiler in node npm npx bun bunx gcc g++ clang go rustc javac; do
    if command -v "$compiler"; then exit 1; fi
done

fc-match -f '%{file}\n' ':lang=zh-cn' | grep 'LXGWWenKaiGBLite-Regular.ttf$'
fc-match -f '%{file}\n' 'Noto Color Emoji' | grep 'NotoColorEmoji.ttf$'
ffmpeg -v error -f lavfi -i color=s=192x96 -vf "drawtext=text=中文:font='LXGW WenKai GB Lite':fontsize=32:fontcolor=white" -frames:v 1 -pix_fmt gray -f rawvideo /tmp/frame.gray
python -c 'assert max(open("/tmp/frame.gray", "rb").read()) > 200'
ffprobe -version | head -n 1
