#!/usr/bin/env bash
# generate-placeholder-icon.sh
#
# 生成 Hackshot 的占位 AppIcon —— 深蓝底 + 白色 "H"。
# 所有 PNG 都是 24bit RGB（无 alpha 通道），方形，无圆角。
# iOS / iPad / Marketing 全 size。
# 同时重写 Assets.xcassets/AppIcon.appiconset/Contents.json。
#
# 依赖：python3 + Pillow（Linux 上 `pip install Pillow` 或 `apt install python3-pil`）。
# 字体：DejaVuSans-Bold（多数 Linux 自带；macOS 上会自动 fallback 到 Helvetica）。
#
# 用法：
#   ./scripts/generate-placeholder-icon.sh
#   COLOR='#000000' LETTER='C' ./scripts/generate-placeholder-icon.sh  # 改色/改字
#
# 正式 icon 设计完成后请整体替换。

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ICONSET_DIR="${REPO_ROOT}/Hackshot/Resources/Assets.xcassets/AppIcon.appiconset"

mkdir -p "${ICONSET_DIR}"

COLOR="${COLOR:-#1E3A5F}"
LETTER="${LETTER:-H}"

python3 - "${ICONSET_DIR}" "${COLOR}" "${LETTER}" <<'PYEOF'
import json, os, sys
from PIL import Image, ImageDraw, ImageFont

iconset_dir, bg_color, letter = sys.argv[1], sys.argv[2], sys.argv[3]

# (filename, pixel_size)
files = [
    ("icon-20@2x.png",          40),
    ("icon-20@3x.png",          60),
    ("icon-29@2x.png",          58),
    ("icon-29@3x.png",          87),
    ("icon-40@2x.png",          80),
    ("icon-40@3x.png",         120),
    ("icon-60@2x.png",         120),   # iPhone App @2x (90022)
    ("icon-60@3x.png",         180),   # iPhone App @3x
    ("icon-20-ipad.png",        20),
    ("icon-20@2x-ipad.png",     40),
    ("icon-29-ipad.png",        29),
    ("icon-29@2x-ipad.png",     58),
    ("icon-40-ipad.png",        40),
    ("icon-40@2x-ipad.png",     80),
    ("icon-76-ipad.png",        76),
    ("icon-76@2x-ipad.png",    152),   # iPad App @2x (90023)
    ("icon-83.5@2x-ipad.png",  167),
    ("icon-1024.png",         1024),   # Marketing
]

FONT_CANDIDATES = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/Library/Fonts/Helvetica.ttc",
    "/System/Library/Fonts/Helvetica.ttc",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
]

def find_font(size):
    for p in FONT_CANDIDATES:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                continue
    return ImageFont.load_default()

def render(size_px, out_path):
    # 纯色 RGB（无 alpha）
    img = Image.new("RGB", (size_px, size_px), bg_color)
    draw = ImageDraw.Draw(img)
    # 字号约为画布 60%
    font_size = max(8, int(size_px * 0.6))
    font = find_font(font_size)
    # 居中：用 textbbox 精确算
    try:
        bbox = draw.textbbox((0, 0), letter, font=font)
        tw = bbox[2] - bbox[0]
        th = bbox[3] - bbox[1]
        x = (size_px - tw) / 2 - bbox[0]
        # 视觉上字母偏上一点点（去掉基线下方空白），稍微往下挪
        y = (size_px - th) / 2 - bbox[1]
    except Exception:
        tw, th = draw.textsize(letter, font=font)
        x = (size_px - tw) / 2
        y = (size_px - th) / 2
    draw.text((x, y), letter, fill="white", font=font)
    # 保险：强制丢掉 alpha
    img = img.convert("RGB")
    img.save(out_path, "PNG", optimize=True)

for fname, px in files:
    out = os.path.join(iconset_dir, fname)
    render(px, out)
    print(f"  wrote {fname} ({px}x{px})")

# Contents.json
images = [
    {"size":"20x20","idiom":"iphone","filename":"icon-20@2x.png","scale":"2x"},
    {"size":"20x20","idiom":"iphone","filename":"icon-20@3x.png","scale":"3x"},
    {"size":"29x29","idiom":"iphone","filename":"icon-29@2x.png","scale":"2x"},
    {"size":"29x29","idiom":"iphone","filename":"icon-29@3x.png","scale":"3x"},
    {"size":"40x40","idiom":"iphone","filename":"icon-40@2x.png","scale":"2x"},
    {"size":"40x40","idiom":"iphone","filename":"icon-40@3x.png","scale":"3x"},
    {"size":"60x60","idiom":"iphone","filename":"icon-60@2x.png","scale":"2x"},
    {"size":"60x60","idiom":"iphone","filename":"icon-60@3x.png","scale":"3x"},
    {"size":"20x20","idiom":"ipad","filename":"icon-20-ipad.png","scale":"1x"},
    {"size":"20x20","idiom":"ipad","filename":"icon-20@2x-ipad.png","scale":"2x"},
    {"size":"29x29","idiom":"ipad","filename":"icon-29-ipad.png","scale":"1x"},
    {"size":"29x29","idiom":"ipad","filename":"icon-29@2x-ipad.png","scale":"2x"},
    {"size":"40x40","idiom":"ipad","filename":"icon-40-ipad.png","scale":"1x"},
    {"size":"40x40","idiom":"ipad","filename":"icon-40@2x-ipad.png","scale":"2x"},
    {"size":"76x76","idiom":"ipad","filename":"icon-76-ipad.png","scale":"1x"},
    {"size":"76x76","idiom":"ipad","filename":"icon-76@2x-ipad.png","scale":"2x"},
    {"size":"83.5x83.5","idiom":"ipad","filename":"icon-83.5@2x-ipad.png","scale":"2x"},
    {"size":"1024x1024","idiom":"ios-marketing","filename":"icon-1024.png","scale":"1x"},
]
contents = {"images": images, "info": {"version": 1, "author": "xcode"}}
with open(os.path.join(iconset_dir, "Contents.json"), "w") as f:
    json.dump(contents, f, indent=2)
    f.write("\n")
print("  wrote Contents.json")
PYEOF

echo "✅ placeholder AppIcon generated at: ${ICONSET_DIR}"
