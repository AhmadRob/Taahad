"""Reads the font of every Mushaf page (CI only) and checks each printed line:
which neighbouring words the font's kerning would push together, whether two
words touch without it, whether each letter exists, and how even the lines are.
usage: audit_page_fonts.py <out.txt> [folder with p<N>.ttf]"""
import io, json, pathlib, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont
root = pathlib.Path(__file__).resolve().parents[1]
pages = json.load(open(root / 'assets/quran/qpc2.json'))['pages']
URL = 'https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v2/ttf/p%d.ttf'
S = 100  # pixels per em

def load(n):
    if len(sys.argv) > 2: return pathlib.Path(sys.argv[2], f'p{n}.ttf').read_bytes()
    for k in range(5):
        try: return urllib.request.urlopen(urllib.request.Request(URL % n, headers={'User-Agent': 'Taahad CI'}), timeout=60).read()
        except Exception as e: err = e
    raise err

def shift(a, b):
    # In right-to-left text either word of the pair may carry the change.
    return sum((getattr(v, 'XAdvance', 0) or 0) for v in (a, b) if v)

def pairs(f):
    out = {}
    for t in (f['kern'].kernTables if 'kern' in f else []): out.update(getattr(t, 'kernTable', {}))
    if 'GPOS' in f:
        for lk in f['GPOS'].table.LookupList.Lookup:
            for st in lk.SubTable:
                st = getattr(st, 'ExtSubTable', st)
                if st.LookupType != 2: continue
                for i, g in enumerate(st.Coverage.glyphs):
                    if st.Format == 1:
                        for r in st.PairSet[i].PairValueRecord: out[(g, r.SecondGlyph)] = shift(r.Value1, r.Value2)
                    else:
                        c = st.ClassDef1.classDefs.get(g, 0)
                        for h in f.getGlyphOrder():
                            r = st.Class1Record[c].Class2Record[st.ClassDef2.classDefs.get(h, 0)]
                            if shift(r.Value1, r.Value2): out[(g, h)] = shift(r.Value1, r.Value2)
    return out

def check(n):
    raw = load(n); f = TTFont(io.BytesIO(raw)); cm = f.getBestCmap(); em = f['head'].unitsPerEm; hm = f['hmtx']
    kern = pairs(f); pil = ImageFont.truetype(io.BytesIO(raw), S, layout_engine=ImageFont.Layout.BASIC)
    res = dict(page=n, kerned=[], touch_on=[], touch_off=[], missing=[], widths=[], other=[])
    if 'GSUB' in f and f['GSUB'].table.LookupList and f['GSUB'].table.LookupList.Lookup: res['other'].append('GSUB')
    def ink(ch, x):  # the letter alone, its origin at x
        im = Image.new('L', (400 * S // 100 * 8, 4 * S)); ImageDraw.Draw(im).text((x, 2.5 * S), ch, font=pil, fill=255, anchor='ls')
        return np.asarray(im) > 128
    for ln, l in enumerate(pages[n - 1]):
        if l[0] != 't': continue
        gs = [(c, w[0], w[1]) for w in l[1] for c in w[2] if c != ' ']
        for c, *_ in gs:
            if ord(c) not in cm: res['missing'].append((ln + 1, hex(ord(c))))
        gs = [g for g in gs if ord(g[0]) in cm]
        res['widths'].append(round(sum(hm[cm[ord(c)]][0] for c, *_ in gs) / em, 3))
        for a, b in zip(gs, gs[1:]):
            k = kern.get((cm[ord(a[0])], cm[ord(b[0])]), 0)
            wb = hm[cm[ord(b[0])]][0] / em * S; base = 1600.0
            A = ink(a[0], base)
            for name, kk in (('touch_off', 0), ('touch_on', k)):
                if name == 'touch_on' and not k: continue
                t = int((A & ink(b[0], base - wb - kk / em * S)).sum())
                if t > 12: res[name].append((ln + 1, f'{a[1]}:{a[2]}', hex(ord(a[0])), hex(ord(b[0])), t))
            if k: res['kerned'].append((ln + 1, f'{a[1]}:{a[2]}', k))
    return res

which = [294] if len(sys.argv) > 2 else range(1, 605)
with ThreadPoolExecutor(6) as ex: rs = list(ex.map(check, which))
out = []
p = lambda *a: out.append(' '.join(map(str, a)))
K = [r for r in rs if r['kerned']]
p('AUDIT pages read:', len(rs)); p('AUDIT pages where kerning moves words:', len(K), '| places:', sum(len(r['kerned']) for r in K))
p('AUDIT not on the first line:', sum(1 for r in K for k in r['kerned'] if k[0] != min(i + 1 for i, l in enumerate(pages[r['page'] - 1]) if l[0] == 't')))
p('AUDIT words touching, kerning on:', sum(len(r['touch_on']) for r in rs), '| kerning off:', sum(len(r['touch_off']) for r in rs))
p('AUDIT letters missing:', sum(len(r['missing']) for r in rs), '| other rules:', [r['page'] for r in rs if r['other']])
for r in rs:
    m = sorted(r['widths'])[len(r['widths']) // 2]
    odd = [w for w in r['widths'] if abs(w / m - 1) > .05]
    if r['kerned'] or r['touch_off'] or r['missing'] or odd:
        p('PAGE', r['page'], 'kerned', r['kerned'], 'touch_on', r['touch_on'], 'touch_off', r['touch_off'], 'missing', r['missing'], 'odd widths', odd, 'median', m)
pathlib.Path(sys.argv[1]).write_text('\n'.join(out) + '\n'); print('\n'.join(out[:6]))
print('All fonts, MB:', round(sum(len(load(n)) for n in range(1, 605)) / 1e6, 1))
