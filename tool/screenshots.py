"""Take phone-sized screenshots of the web build in demo mode.

Usage: python tool/screenshots.py http://localhost:8080/Taahad/ out_dir
"""
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

BASE, OUT = sys.argv[1], Path(sys.argv[2])
OUT.mkdir(parents=True, exist_ok=True)

SCREENS = [
    ("onboarding", "screen=onboarding"),
    ("portion", "screen=portion"),
    ("home", "screen=home"),
    ("home-friday", "screen=home&friday=1"),
    ("kahf", "screen=kahf"),
    ("quiz", "screen=quiz"),
    ("quiz-correct", "screen=quiz&pick=right"),
    ("quiz-wrong", "screen=quiz&pick=wrong"),
    ("quiz-surah", "screen=quiz&type=whichSurah"),
    ("quiz-page", "screen=quiz&type=pageStart&pick=right"),
    ("quiz-similar", "screen=quiz&type=similarComplete&pick=right"),
    ("results", "screen=results"),
    ("map", "screen=map"),
    ("similar", "screen=similar"),
    ("progress", "screen=progress"),
    ("settings", "screen=settings"),
]

# Arabic: every screen in every style (light), plus dark for key screens.
# English: key screens in the main style.
KEY = {"home", "home-friday", "quiz-correct", "map", "settings"}
RUNS = []
for style in ("teal", "mushaf", "minimal"):
    for name, q in SCREENS:
        RUNS.append(("ar", style, "light", name, q))
        if name in KEY:
            RUNS.append(("ar", style, "dark", name, q))
for name, q in SCREENS:
    if name in KEY | {"progress", "similar"}:
        RUNS.append(("en", "teal", "light", name, q))

with sync_playwright() as p:
    browser = p.chromium.launch()
    for lang, style, theme, name, query in RUNS:
        ctx = browser.new_context(
            viewport={"width": 390, "height": 844},
            device_scale_factor=2,
            locale=lang,
        )
        page = ctx.new_page()
        url = f"{BASE}?demo=1&lang={lang}&style={style}&theme={theme}&{query}"
        page.goto(url, wait_until="networkidle")
        page.wait_for_timeout(9000 if "similar" in query else 4500)
        file = OUT / f"{lang}-{style}-{theme}-{name}.png"
        page.screenshot(path=str(file))
        print("saved", file)
        ctx.close()
    browser.close()
