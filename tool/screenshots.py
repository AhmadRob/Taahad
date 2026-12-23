"""Take phone-sized screenshots of the web build in demo mode.

Usage: python tool/screenshots.py http://localhost:8080/Taahad/ out_dir
"""
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

BASE, OUT = sys.argv[1], Path(sys.argv[2])
OUT.mkdir(parents=True, exist_ok=True)

SHOTS = [
    ("onboarding", "screen=onboarding"),
    ("portion", "screen=portion"),
    ("home", "screen=home"),
    ("quiz", "screen=quiz"),
    ("quiz-correct", "screen=quiz&pick=right"),
    ("quiz-wrong", "screen=quiz&pick=wrong"),
    ("quiz-surah", "screen=quiz&type=whichSurah"),
    ("quiz-complete", "screen=quiz&type=completeVerse&pick=right"),
    ("results", "screen=results"),
    ("map", "screen=map"),
    ("similar", "screen=similar"),
    ("quiz-page", "screen=quiz&type=pageStart&pick=right"),
    ("quiz-similar", "screen=quiz&type=similarComplete&pick=right"),
    ("progress", "screen=progress"),
    ("settings", "screen=settings"),
]

with sync_playwright() as p:
    browser = p.chromium.launch()
    for lang in ("ar", "en"):
        for theme in ("light", "dark"):
            for name, query in SHOTS:
                if theme == "dark" and name not in ("home", "map", "quiz-correct", "progress"):
                    continue
                ctx = browser.new_context(
                    viewport={"width": 390, "height": 844},
                    device_scale_factor=2,
                    locale=lang,
                )
                page = ctx.new_page()
                url = f"{BASE}?demo=1&lang={lang}&theme={theme}&{query}"
                page.goto(url, wait_until="networkidle")
                page.wait_for_timeout(9000 if name == 'similar' or 'similar' in query else 5000)  # fonts + first frames
                file = OUT / f"{lang}-{theme}-{name}.png"
                page.screenshot(path=str(file))
                print("saved", file)
                ctx.close()
    browser.close()
