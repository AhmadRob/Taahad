"""Store pictures (1080 x 1920) and the feature posts, from real app screens.
usage: build.py <screenshots folder> <kit folder> <out folder>"""
import re, sys, pathlib
from PIL import Image
from playwright.sync_api import sync_playwright
shots, kit, out = (pathlib.Path(a).resolve() for a in sys.argv[1:4])
fonts = pathlib.Path(__file__).resolve().parents[2] / 'assets/fonts'
STORE = {
 'ar': [('lens', 'صفحة المصحف<br>بألوان حفظك'), ('today-part', 'مراجعة يومك جاهزة'),
        ('quiz-wrong', 'يسألك عن محفوظك فقط'), ('hifz', 'اعرف أين ضعف حفظك'),
        ('parcel-good', 'جهّز اختبارًا لمن تحب'), ('new-hifz', 'استمع، ثم اقرأ، ثم سمّع'),
        ('verse-saadi', 'التفسير دون إنترنت'), ('day-complete', 'أتمم مراجعتك<br>لتلتقي النقطتان')],
 'en': [('lens', 'The Mushaf, coloured<br>by your memory'), ('today-part', "Today's revision,<br>ready"),
        ('quiz-wrong', 'It asks only about<br>what you know'), ('hifz', 'See where your<br>hifz is weak'),
        ('parcel-good', 'Prepare a test<br>for a friend'), ('new-hifz', 'Listen, read,<br>then recite'),
        ('verse-en', 'Tafsir, offline'), ('day-complete', 'Finish the day,<br>and the two dots meet')],
}
# A little room above the header, where a phone has its status bar, so the
# round corners cut nothing. The two green covers have no header.
def room(name):
    im = Image.open(shots / f'{name}.png').convert('RGB')
    if name.endswith(('parcel-good', 'day-complete')): return shots / f'{name}.png'
    top = 60; big = Image.new('RGB', (im.width, im.height + top))
    big.paste(im.crop((0, 0, im.width, 1)).resize((im.width, top)), (0, 0)); big.paste(im, (0, top))
    out.mkdir(parents=True, exist_ok=True); file = out / f'_{name}.png'; big.save(file); return file
story = {c: (kit / f'4-stories-and-reels/story-cover-{c}.svg').read_text() for c in ('green', 'light')}
def pattern(c):
    s = story[c]; i = s.index('<g id="pattern"'); return s[i:s.index('</g>', i) + 4]
CSS = f'''@font-face{{font-family:"IBM Plex Sans Arabic";font-weight:600;src:url(file://{fonts}/IBMPlexSansArabic-SemiBold.ttf)}}
@font-face{{font-family:"IBM Plex Sans Arabic";font-weight:500;src:url(file://{fonts}/IBMPlexSansArabic-Medium.ttf)}}
@font-face{{font-family:"IBM Plex Sans Arabic";font-weight:400;src:url(file://{fonts}/IBMPlexSansArabic-Regular.ttf)}}
*{{margin:0;box-sizing:border-box}}'''
def store(lang, name, text, green):
    bg, ink = ('#004D40', '#fff') if green else ('#fff', '#004D40')
    fade = 'rgba(0,77,64,.55)' if green else 'rgba(255,255,255,.55)'
    return f'''<style>{CSS}body{{width:1080px;height:1920px;background:{bg};position:relative;overflow:hidden;font-family:"IBM Plex Sans Arabic"}}
svg{{position:absolute;inset:0}}.f{{position:absolute;inset:0;background:radial-gradient(75% 26% at 50% 12%,{bg} 55%,transparent),{fade}}}
h1{{position:absolute;top:0;width:100%;height:372px;display:flex;align-items:center;justify-content:center;text-align:center;font-weight:600;font-size:{86 if lang == "ar" else 80}px;line-height:1.38;color:{ink}}}
.p{{position:absolute;left:130px;top:372px;width:820px;border:18px solid #12302B;border-radius:92px;background:#12302B;overflow:hidden;{'outline:3px solid #3FA195' if green else ''}}}
.p img{{display:block;width:784px;border-radius:74px}}</style>
<svg width="1080" height="1920">{pattern('green' if green else 'light')}</svg><div class="f"></div>
<h1 dir="{'rtl' if lang == 'ar' else 'ltr'}"><span>{text}</span></h1><div class="p"><img src="file://{room(f'{lang}-teal-light-{name}')}"></div>'''
def feature(color):
    s = (kit / f'3-instagram-posts/post-feature-{color}.svg').read_text()
    s = re.sub(r'<g id="delete-when-screen-is-in">.*?</g>', '', s, flags=re.S)
    m = re.search(r'<rect id="screen-goes-here-780x1688" x="([\d.]+)" y="([\d.]+)" width="([\d.]+)" height="([\d.]+)" rx="([\d.]+)"[^>]*/>', s)
    x, y, w, h, r = m.groups()
    pic = (f'<clipPath id="screen"><rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"/></clipPath>'
           f'<image href="file://{room('ar-teal-light-lens')}" x="{x}" y="{y}" width="{w}" height="{h}" clip-path="url(#screen)" preserveAspectRatio="xMidYMin meet"/>')
    return f'<style>{CSS}svg{{display:block}}</style>' + s.replace(m[0], m[0].replace('#EAF6F4', '#FFFFFF') + pic)
with sync_playwright() as p:
    b = p.chromium.launch(); tmp = out / '_.html'
    def snap(html, w, h, file):
        file.parent.mkdir(parents=True, exist_ok=True); tmp.write_text('<!DOCTYPE html><meta charset=utf-8>' + html)
        pg = b.new_page(viewport={'width': w, 'height': h}); pg.goto(f'file://{tmp}'); pg.evaluate('document.fonts.ready'); pg.wait_for_timeout(250)
        pg.screenshot(path=str(file)); pg.close()
    out.mkdir(parents=True, exist_ok=True)
    for lang, items in STORE.items():
        for i, (n, t) in enumerate(items):
            snap(store(lang, n, t, i % 2 == 0), 1080, 1920, out / f'store-{lang}/{i + 1}-{n}.png')
    for c in ('green', 'light'):
        snap(feature(c), 1080, 1350, out / f'posts/post-memory-lens-{c}.png')
    tmp.unlink(); b.close()
    for f in out.glob('_*.png'): f.unlink()
