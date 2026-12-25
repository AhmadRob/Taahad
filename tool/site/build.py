"""Builds web/site (the page that presents the app).
usage: build.py <folder of app screenshots> <QPC V2 page 294 .ttf>"""
import json, subprocess, sys, pathlib
from fontTools.ttLib import TTFont
from PIL import Image
shots, pagefont = pathlib.Path(sys.argv[1]), sys.argv[2]
root = pathlib.Path(__file__).resolve().parents[2]
out = root / 'web/site'
here = pathlib.Path(__file__).parent

# ---- the live Mushaf page: Al-Kahf 5-15, as printed
PAGE = 294
weak, fresh, strong = {9, 14}, set(), {5, 6, 7, 10, 12, 15}
f = TTFont(pagefont); cmap = f.getBestCmap(); adv = f['hmtx']; em = f['head'].unitsPerEm
page = json.load(open(root / 'assets/quran/qpc2.json'))['pages'][PAGE - 1]
words = [w for l in page if l[0] == 't' for w in l[1]]
ends = {id(w) for i, w in enumerate(words) if i + 1 == len(words) or words[i + 1][:2] != w[:2]}
html = []
for l in page:
    assert l[0] == 't'
    width = sum(adv[cmap[ord(c)]][0] for w in l[1] for c in w[2] if c != ' ') / em
    runs = []
    for s, a, g in ((w[0], w[1], w) for w in l[1]):
        t = g[2].replace(' ', '')
        body, mark = (t[:-1], t[-1]) if id(g) in ends else (t, '')
        if runs and runs[-1][0] == a: runs[-1][1] += body; runs[-1][2] += mark
        else: runs.append([a, body, mark])
    spans = ''.join(
        f'<span class="{"w" if a in weak else "m" if a in strong else "s"}">{b}'
        + (f'<i>{m}</i>' if m else '') + '</span>' for a, b, m in runs)
    html.append(f'<div style="--w:{width:.4f}">{spans}</div>')
counts = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,29,19]
verse = json.load(open(root / 'assets/quran/hafs.json'))['text'][sum(counts) + 25]
verse = ' '.join(verse.split()[-4:])
assert len(counts) == 82
tpl = (here / 'index.html').read_text()
(out / 'index.html').write_text(tpl.replace('{{PAGE}}', '\n'.join(html)).replace('{{VERSE}}', verse))

# ---- fonts, cut to what the page uses
def cut(src, name, text=None, uni=None):
    subprocess.run(['pyftsubset', str(src), f'--output-file={out / name}', '--flavor=woff2',
        '--layout-features=*', *( [f'--text={text}'] if text else []), *([f'--unicodes={uni}'] if uni else [])], check=True)
# The page font's kerning is stray (it pushes مَّا into لَهُم), so it is left out.
subprocess.run(['pyftsubset', pagefont, f"--output-file={out / 'p294.woff2'}", '--flavor=woff2',
    '--text=' + ''.join(w[2] for w in words), '--layout-features=', '--drop-tables+=GPOS,GSUB,GDEF,kern'], check=True)
for w in ('Regular', 'SemiBold'):
    cut(root / f'assets/fonts/IBMPlexSansArabic-{w}.ttf', f'plex-{w}.woff2',
        uni='U+0020-007E,U+00A0-00FF,U+0600-06FF,U+2010-2026,U+FB50-FDFF,U+FE70-FEFF')
cut(root / 'assets/fonts/UthmanicHafs.ttf', 'hafs.woff2', uni='U+0020,U+0600-06FF,U+08D0-08FF')

# ---- pictures of the app
for lang in ('ar', 'en'):
    for n in ('today-part', 'quiz-wrong', 'hifz', 'parcel', 'parcel-good'):
        im = Image.open(shots / f'{lang}-teal-light-{n}.png').convert('RGB')
        im.resize((600, round(im.height * 600 / im.width)), Image.LANCZOS).save(out / f'img/{lang}-{n}.webp', quality=86, method=6)
