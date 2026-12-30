"""Add web assets and classes.dex to a linked APK with correct zip entry paths.

Usage: python package_apk.py <apk> <assets-www-dir> <classes.dex>
"""
import os
import sys
import zipfile

COMPRESS_EXT = {".html", ".htm", ".js", ".mjs", ".css", ".json", ".map", ".txt", ".svg"}
FIXED_TIME = (2026, 12, 24, 0, 0, 0)


def add(zf, path, arcname, compress):
    info = zipfile.ZipInfo(arcname, date_time=FIXED_TIME)
    info.compress_type = zipfile.ZIP_DEFLATED if compress else zipfile.ZIP_STORED
    info.external_attr = 0o644 << 16
    with open(path, "rb") as handle:
        data = handle.read()
    zf.writestr(info, data, compress_type=info.compress_type)


def main():
    if len(sys.argv) != 4:
        raise SystemExit("usage: package_apk.py <apk> <assets-www-dir> <classes.dex>")
    apk, assets_root, dex_path = sys.argv[1:4]
    with zipfile.ZipFile(apk, "a") as zf:
        existing = set(zf.namelist())
        for dirpath, dirnames, filenames in os.walk(assets_root):
            dirnames.sort()
            for name in sorted(filenames):
                if name.startswith(".") or name == ".nojekyll":
                    continue
                full = os.path.join(dirpath, name)
                rel = os.path.relpath(full, assets_root).replace(os.sep, "/")
                arcname = "assets/www/" + rel
                if arcname in existing:
                    continue
                ext = os.path.splitext(name)[1].lower()
                add(zf, full, arcname, ext in COMPRESS_EXT)
                print("added", arcname)
        if "classes.dex" not in existing:
            add(zf, dex_path, "classes.dex", False)  # stored, zipalign aligns it
            print("added classes.dex")


if __name__ == "__main__":
    main()
