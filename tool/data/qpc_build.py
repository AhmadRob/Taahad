"""Exact Madinah Mushaf pages (1421 print, QPC V2), as quran.com draws them.

Each page has its own King Fahd font in which every word is one glyph, so
lines come out exactly as printed. This script writes:
  assets/quran/qpc2.json      pages -> lines -> words (verse, glyphs)
  assets/fonts/QpcSurahNames.ttf   surah header calligraphy, surah n at U+E000+n
  assets/fonts/QpcBasmala.ttf      the printed basmala
  <fonts_out>/pNNN.ttf        page fonts (hinting removed), served from the
                              web site and cached on the phone
Source: github.com/zonetecde/mushaf-layout (data from quran.com, fonts by
King Fahd Glorious Quran Printing Complex).
Usage: qpc_build.py <mushaf-layout dir> <app dir> <fonts_out>
"""
import json, os, sys
from fontTools.ttLib import TTFont
import uharfbuzz as hb

src, app, fonts_out = sys.argv[1:4]

pages = []
for p in range(1, 605):
    d = json.load(open(f'{src}/mushaf/QPC2/page-{p:03d}.json'))
    lines = []
    for ln in sorted(d['lines'], key=lambda l: l['line']):
        if ln['type'] == 'surah-header':
            lines.append(['h', int(ln['surah'])])
        elif ln['type'] == 'basmala':
            lines.append(['b'])
        else:
            words = []
            for w in ln['words']:
                s, a, _ = map(int, w['location'].split(':'))
                words.append([s, a, w['qpcV2']])
            lines.append(['t', words])
    pages.append(lines)
json.dump({'source': 'QPC V2 (Madinah 1421) via quran.com / zonetecde/mushaf-layout',
           'pages': pages},
          open(f'{app}/assets/quran/qpc2.json', 'w'), ensure_ascii=False,
          separators=(',', ':'))

# Surah names: give each name glyph its own code point.
path = f'{src}/fonts/Surahs.ttf'
face = hb.Face(hb.Blob.from_file_path(path)); font = hb.Font(face)
f = TTFont(path)
order = f.getGlyphOrder()
names = {}
for n in range(1, 115):
    b = hb.Buffer(); b.add_str(f'surah{n:03d}'); b.guess_segment_properties()
    hb.shape(font, b, {})
    names[n] = order[b.glyph_infos[-1].codepoint]
assert len(set(names.values())) == 114, 'surah name glyphs not unique'
for t in f['cmap'].tables:
    if t.isUnicode():
        for n, g in names.items():
            t.cmap[0xE000 + n] = g
f.save(f'{app}/assets/fonts/QpcSurahNames.ttf')

import shutil
shutil.copy(f'{src}/fonts/QPC2/QPC2BSML.ttf', f'{app}/assets/fonts/QpcBasmala.ttf')

os.makedirs(fonts_out, exist_ok=True)
for p in range(1, 605):
    f = TTFont(f'{src}/fonts/QPC2/p{p:03d}.woff2'); f.flavor = None
    for t in ['fpgm', 'prep', 'cvt ', 'VDMX', 'hdmx', 'LTSH']:
        if t in f: del f[t]
    for g in f['glyf'].glyphs.values():
        if hasattr(g, 'program'): g.program = None
    f.save(f'{fonts_out}/p{p:03d}.ttf')
print('done')
