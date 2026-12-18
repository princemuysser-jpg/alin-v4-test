#!/usr/bin/env python3
"""Create ALIN Business launcher icons from the approved brand artwork.

Requires Pillow. Used after flutter create for native platform assets and
before flutter build web for PWA icons. The artwork lives in tool/brand/.
From 10 December to 15 January the New Year version (_ny) is used, so a
build after the season goes back to the normal icon on its own.
"""
from pathlib import Path
from datetime import date
from PIL import Image
import json
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "tool" / "brand"
BLUE = "#0038A0"

def new_year_season(today=None):
    today = today or date.today()
    return (today.month == 12 and today.day >= 10) or (today.month == 1 and today.day <= 15)

def art(name):
    suffix = "_ny" if new_year_season() else ""
    return Image.open(BRAND / f"{name}{suffix}.png")

def build_icon():
    """Full-bleed square icon (iOS, maskable PWA)."""
    return art("full").convert("RGB")

def save(image, path, size):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.Resampling.LANCZOS).save(path, "PNG", optimize=True)
    print(f"icon: {path.relative_to(ROOT)} ({size}px)")

def web(master):
    tile = art("tile")
    for size in [192, 512]:
        save(tile, ROOT / "web" / "icons" / f"business-icon-{size}.png", size)
    save(master, ROOT / "web" / "icons" / "business-maskable-512.png", 512)
    save(master, ROOT / "web" / "icons" / "apple-touch-icon.png", 180)
    save(tile, ROOT / "web" / "favicon.png", 96)

def android(master):
    directory = ROOT / "android" / "app" / "src" / "main" / "res"
    for density, size in [
        ("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
        ("xxhdpi", 144), ("xxxhdpi", 192)
    ]:
        save(master, directory / f"mipmap-{density}" / "ic_launcher.png", size)
    # Force Android 8+ launcher to use the same branded icon.
    adaptive = directory / "mipmap-anydpi-v26"
    adaptive.mkdir(parents=True, exist_ok=True)
    (adaptive / "ic_launcher.xml").write_text(
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">'
        '<background android:drawable="@color/alin_business_icon_background"/>'
        '<foreground android:drawable="@mipmap/ic_launcher_foreground"/>'
        '</adaptive-icon>', encoding="utf-8"
    )
    values = directory / "values"
    values.mkdir(parents=True, exist_ok=True)
    (values / "alin_business_icon_background.xml").write_text(
        '<resources><color name="alin_business_icon_background">'+BLUE+'</color></resources>',
        encoding="utf-8"
    )
    # Transparent foreground with the mark kept in the adaptive safe zone.
    foreground = art("foreground")
    save(foreground, directory / "mipmap-xxxhdpi" / "ic_launcher_foreground.png", 432)
    for density in ["mdpi","hdpi","xhdpi","xxhdpi"]:
        side = {"mdpi":108,"hdpi":162,"xhdpi":216,"xxhdpi":324}[density]
        save(foreground, directory / f"mipmap-{density}" / "ic_launcher_foreground.png", side)

def ios(master):
    directory = ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    contents = directory / "Contents.json"
    if not contents.exists():
        raise RuntimeError("Flutter iOS AppIcon.appiconset missing")
    data = json.loads(contents.read_text(encoding="utf-8"))
    for entry in data.get("images", []):
        name = entry.get("filename")
        size_string = entry.get("size", "0x0")
        if not name:
            continue
        points = float(size_string.split("x")[0])
        scale = int(entry.get("scale", "1x").rstrip("x"))
        px = int(round(points * scale))
        if px:
            save(master, directory / name, px)
    # Generated Flutter iOS icons may use multiple filenames at the same size.

def main():
    platform = sys.argv[1] if len(sys.argv) > 1 else "web"
    master = build_icon()
    if platform == "web":
        web(master)
    elif platform == "android":
        android(master)
    elif platform == "ios":
        ios(master)
    else:
        raise SystemExit(f"unknown platform: {platform}")

if __name__ == "__main__":
    main()
