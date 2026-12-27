"""Take phone-sized screenshots of the web build in demo mode.

Usage: python tool/screenshots.py http://localhost:8080/Taahad/ out_dir
"""
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

BASE, OUT = sys.argv[1], Path(sys.argv[2])
OUT.mkdir(parents=True, exist_ok=True)

SCREENS = [
    ("opening", "screen=opening"),
    ("day-complete", "screen=day-complete&done=1"),
    ("milestone", "screen=milestone"),
    ("milestone-card", "screen=milestone-card"),
    ("new-hifz", "screen=new-hifz"),
    ("report", "screen=report"),
    ("how", "screen=how"),
    ("wall", "screen=wall"),
    ("today-part", "screen=home&part=8"),
    ("player", "screen=player"),
    ("player-paused", "screen=player&paused=1"),
    ("hands", "screen=hands"),
    ("khatma", "screen=khatma"),
    ("verse-first", "screen=verse&s=67&a=1"),
    ("verse-saadi", "screen=verse&s=2&a=4&book=saadi"),
    ("verse-en", "screen=verse&s=2&a=4&book=enkathir"),
    ("onboarding", "screen=onboarding"),
    ("name", "screen=name"),
    ("portion", "screen=portion"),
    ("tests", "screen=tests"),
    ("prepare", "screen=prepare"),
    ("prepare-2", "screen=prepare&step=1"),
    ("prepare-3", "screen=prepare&step=2"),
    ("parcel", "screen=parcel"),
    ("parcel-reply", "screen=parcel-reply"),
    ("parcel-good", "screen=parcel-result&good=1"),
    ("parcel-more", "screen=parcel-result"),
    ("quiz", "screen=quiz"),
    ("goal", "screen=goal"),
    ("today-first", "screen=home&first=1&guide=0"),
    ("quiz-guide", "screen=quiz&guide=1"),
    ("quiz-guide-answer", "screen=quiz&guide=2&pick=right"),
    ("results-first", "screen=results&first=1"),
    ("today", "screen=home"),
    ("today-done", "screen=home&done=1"),
    ("today-friday", "screen=home&friday=1"),
    ("practice", "screen=practice"),
    ("hifz", "screen=hifz"),
    ("listening", "screen=listening"),
    ("joins", "screen=joins"),
    ("joins-shown", "screen=joins&shown=1"),
    ("index-juz", "screen=index&tab=1"),
    ("index-hizb", "screen=index&tab=2"),
    ("juz-test", "screen=juz-test"),
    ("mushaf-home", "screen=mushaf-home"),
    ("mushaf", "screen=mushaf"),
    ("mushaf-p293", "screen=mushaf&page=293"),
    ("mushaf-p216", "screen=mushaf&page=216"),
    ("mushaf-p294", "screen=mushaf&page=294"),
    ("mushaf-p250", "screen=mushaf&page=250"),
    ("mushaf-p582", "screen=mushaf&page=582"),
    ("lens", "screen=mushaf&lens=1"),
    ("mushaf-p1", "screen=mushaf&page=1"),
    ("mushaf-p2", "screen=mushaf&page=2"),
    ("mushaf-p50", "screen=mushaf&page=50"),
    ("mushaf-p187", "screen=mushaf&page=187"),
    ("mushaf-p604", "screen=mushaf&page=604"),
    ("mushaf-large", "screen=mushaf&scale=1.6"),
    ("quiz-wrong", "screen=quiz&pick=wrong"),
    ("quiz-page", "screen=quiz&type=pageStart&pick=right"),
    ("quiz-similar", "screen=quiz&type=similarComplete&pick=right"),
    ("results", "screen=results"),
    ("similar", "screen=similar"),
    ("progress", "screen=progress"),
    ("settings", "screen=settings"),
    ("kahf", "screen=kahf"),
]

# Arabic: every screen in the main style; key screens in the other styles
# and in dark mode. English: key screens in the main style.
KEY = {"tests", "prepare-2", "parcel-more", "parcel-good", "quiz", "today", "today-done", "hifz", "mushaf", "mushaf-home", "practice", "quiz-wrong", "settings", "today-part", "milestone", "player"}
RUNS = []
for name, q in SCREENS:
    RUNS.append(("ar", "teal", "light", name, q))
for style in ("teal", "mushaf", "minimal"):
    for name, q in SCREENS:
        if name in KEY:
            if style != "teal":
                RUNS.append(("ar", style, "light", name, q))
            RUNS.append(("ar", style, "dark", name, q))
for name, q in SCREENS:
    if name in KEY | {"onboarding", "goal", "results", "day-complete", "milestone-card", "verse-en", "lens", "parcel", "new-hifz", "joins", "joins-shown", "index-juz", "juz-test"}:
        RUNS.append(("en", "teal", "light", name, q))
for size in ("768x1024", "1024x768", "800x1280"):
    for name, q in SCREENS:
        if name in ("mushaf", "mushaf-p1", "mushaf-p50", "mushaf-p293", "mushaf-p216", "player", "today", "hifz"):
            RUNS.append(("ar", "teal", "light", f"{name}@{size}", q))

with sync_playwright() as p:
    browser = p.chromium.launch()
    for lang, style, theme, name, query in RUNS:
        # "name@768x1024" is a tablet.
        size = name.split("@")[1].split("x") if "@" in name else (390, 844)
        ctx = browser.new_context(
            viewport={"width": int(size[0]), "height": int(size[1])},
            device_scale_factor=2,
            locale=lang,
        )
        page = ctx.new_page()
        url = f"{BASE}?demo=1&lang={lang}&style={style}&theme={theme}&{query}"
        page.goto(url, wait_until="networkidle")
        page.wait_for_timeout(9000 if ("similar" in query or "mushaf" in query or "verse" in query or "player" in query or "khatma" in query) else 4500)
        file = OUT / f"{lang}-{style}-{theme}-{name}.png"
        page.screenshot(path=str(file))
        print("saved", file)
        ctx.close()
    browser.close()
