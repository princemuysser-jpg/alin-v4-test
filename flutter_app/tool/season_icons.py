#!/usr/bin/env python3
"""Pick the store app's launcher icon for the season.

From 10 December to 15 January builds use the New Year icon set in
tool/season_ny/. Outside that period nothing changes, so the next build
after the season goes back to the normal icon on its own.

  python3 tool/season_icons.py android      copy the New Year Android icons in season
  python3 tool/season_icons.py icon-source  print the square icon to use (iOS / web)
"""
from datetime import date
from pathlib import Path
import shutil
import sys

ROOT = Path(__file__).resolve().parents[1]
SEASON = ROOT / "tool" / "season_ny"


def new_year_season(today=None):
    today = today or date.today()
    return (today.month == 12 and today.day >= 10) or (today.month == 1 and today.day <= 15)


def android():
    if not new_year_season():
        print("season icons: normal Android icons")
        return
    source = SEASON / "android" / "res"
    target = ROOT / "android" / "app" / "src" / "main" / "res"
    for file in sorted(source.rglob("*.png")):
        dest = target / file.relative_to(source)
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(file, dest)
        print(f"season icons: {dest.relative_to(ROOT)}")


def icon_source():
    path = SEASON / "app_icon.png" if new_year_season() else ROOT / "assets" / "images" / "alin_icon.png"
    print(path.relative_to(ROOT))


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    if mode == "android":
        android()
    elif mode == "icon-source":
        icon_source()
    else:
        raise SystemExit("usage: season_icons.py android|icon-source")
