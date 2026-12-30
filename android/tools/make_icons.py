"""Generate Android launcher mipmaps from the web app's favicon.ico.

Usage: python tools/make_icons.py [path-to-favicon.ico]
"""
import os
import sys

from PIL import Image

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = sys.argv[1] if len(sys.argv) > 1 else r"D:\Download\remake\apps\web\public\favicon.ico"
sizes = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}

image = Image.open(src).convert("RGBA")
print("source:", image.size)
for dpi, size in sizes.items():
    out_dir = os.path.join(root, "res", "mipmap-" + dpi)
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, "ic_launcher.png")
    image.resize((size, size), Image.LANCZOS).save(out, "PNG", optimize=True)
    print("wrote", out)
