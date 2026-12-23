"""Builds assets/quran/mushaf.json: the Madinah Mushaf page layout for the
KFGQPC Hafs v18 text and font.

The King Fahd data gives each verse's page and first/last line. Where a
line breaks inside a verse is not given, so it is solved per page: words
are measured with the real font (HarfBuzz) and split so that every line
is as close as possible to the same width (lines are fully justified in the
printed Mushaf), keeping each verse's first and last word on its lines.
"""
import json, sys, unicodedata
import uharfbuzz as hb

DATA, FONT, OUT = sys.argv[1:4]
QPC = sys.argv[4] if len(sys.argv) > 4 else None
kf = json.load(open(DATA))
blob = hb.Blob.from_file_path(FONT)
face = hb.Face(blob)
font = hb.Font(face)

def width(text):
    buf = hb.Buffer(); buf.add_str(text); buf.guess_segment_properties()
    hb.shape(font, buf, {})
    return sum(p.x_advance for p in buf.glyph_positions)

SPACE = width(' ')
PAUSE = set('\u06d6\u06d7\u06d8\u06d9\u06da\u06db\u06dc\u06dd\u06de\u06e9')

def tokens(text):
    out = []
    pending = ''
    for w in text.split(' '):
        if not w: continue
        if w == '۞':
            pending = w + ' '
            continue
        if out and all(c in PAUSE or unicodedata.category(c).startswith('M') for c in w):
            out[-1] += ' ' + w
            continue
        out.append(pending + w)
        pending = ''
    return out

verses = []  # index = global verse index
by_page = {}
for x in kf:
    toks = tokens(x['aya_text'])
    v = dict(s=x['sora'], a=x['aya_no'], p=x['page'], ls=x['line_start'],
             le=x['line_end'], t=toks, w=[width(t) for t in toks])
    verses.append(v)
    by_page.setdefault(x['page'], []).append(v)

# Word lines from the published Madinah layout (quran.com, QPC V2), used
# where its line span for a verse matches the King Fahd data.
forced = {}
if QPC:
    import glob
    for f in sorted(glob.glob(QPC + '/page-*.json')):
        d = json.load(open(f))
        for ln in d['lines']:
            for w in ln.get('words', []):
                if all(c in '٠١٢٣٤٥٦٧٨٩ ' for c in w['word']): continue
                s_, a_, i_ = map(int, w['location'].split(':'))
                forced.setdefault((s_, a_), {})[i_ - 1] = ln['line']
used_forced = 0
for v in verses:
    f = forced.get((v['s'], v['a']))
    if not f or len(f) != len(v['t']): continue
    if min(f.values()) != v['ls'] or max(f.values()) != v['le']: continue
    v['f'] = [f[i] for i in range(len(v['t']))]
    used_forced += 1
print('verses with published breaks:', used_forced)

def solve(page_verses, lines, W):
    toks = []  # (verse, idx, width, lo, hi)
    for v in page_verses:
        n = len(v['t'])
        for i in range(n):
            if n == 1: lo = v['ls']; hi = v['le']
            elif i == 0: lo = hi = v['ls']
            elif i == n - 1: lo = hi = v['le']
            else: lo, hi = v['ls'], v['le']
            if 'f' in v and use_forced: lo = hi = v['f'][i]
            toks.append((v, i, v['w'][i], lo, hi))
    n, k = len(toks), len(lines)
    INF = float('inf')
    best = [[INF] * (k + 1) for _ in range(n + 1)]
    back = [[-1] * (k + 1) for _ in range(n + 1)]
    best[0][0] = 0
    for j in range(1, k + 1):
        ln = lines[j - 1]
        for end in range(1, n + 1):
            wsum = 0
            for start in range(end - 1, -1, -1):
                t = toks[start]
                if not (t[3] <= ln <= t[4]): break
                wsum += t[2] + (SPACE if start < end - 1 else 0)
                if best[start][j - 1] == INF: continue
                c = best[start][j - 1] + (W - wsum) ** 2
                if c < best[end][j]:
                    best[end][j] = c; back[end][j] = start
    if best[n][k] == INF: return None
    groups = []; end = n
    for j in range(k, 0, -1):
        start = back[end][j]; groups.append(toks[start:end]); end = start
    groups.reverse()
    return groups

pages = []
bad = []
for p in range(1, 605):
    pv = by_page[p]
    text_lines = sorted({l for v in pv for l in range(v['ls'], v['le'] + 1)})
    total = sum(sum(v['w']) + SPACE * (len(v['w']) - 1) for v in pv)
    W = total / len(text_lines)
    use_forced = True
    groups = solve(pv, text_lines, W)
    if not groups:
        use_forced = False
        groups = solve(pv, text_lines, W)
    if groups:
        widths = [sum(t[2] for t in g) + SPACE * (len(g) - 1) for g in groups]
        full = sorted(widths)[len(widths) // 2]
        groups = solve(pv, text_lines, full) or groups
    if not use_forced: bad.append(('fallback', p))
    if not groups:
        bad.append(p); pages.append(None); continue
    widths = [sum(t[2] for t in g) + SPACE * (len(g) - 1) for g in groups]
    gl = dict(zip(text_lines, groups))
    # Lines with no verse: surah header and basmala.
    starts = {v['ls']: v['s'] for v in pv if v['a'] == 1}
    lines = []
    last = 15 if p > 2 else 8
    pending_header = []
    ln = 1
    gaps = [l for l in range(1, last + 1) if l not in gl]
    for l in range(1, last + 1):
        if l in gl:
            segs = []
            for (v, i, w, lo, hi) in gl[l]:
                key = verses.index(v) if False else None
            # compress to [s, a, i0, i1] runs
            run = []
            for (v, i, w, lo, hi) in gl[l]:
                if run and run[-1][0] == v['s'] and run[-1][1] == v['a']:
                    run[-1][3] = i
                else:
                    run.append([v['s'], v['a'], i, i])
            lines.append({'k': 't', 'r': run})
        else:
            lines.append({'k': 'g'})
    # Name the gap lines: before a surah start, header then basmala.
    for idx, l in enumerate(range(1, last + 1)):
        if lines[idx]['k'] != 'g': continue
        # the next text line
        nxt = next((m for m in range(l + 1, last + 1) if m in gl), None)
        if nxt is not None and nxt in starts:
            s = starts[nxt]
            gap_run = [m for m in range(l, nxt)]
            if s in (1, 9) or p in (1, 2) and s == 1:
                # header only (Al-Fatiha's basmala is its verse 1; At-Tawbah has none)
                lines[idx] = {'k': 'h', 's': s} if l == nxt - 1 else {'k': 'h', 's': s}
            else:
                lines[idx] = {'k': 'b'} if l == nxt - 1 else {'k': 'h', 's': s}
        else:
            # gap at the end of a page: header (and basmala) of the surah on the next page
            nxt_surah = by_page[p + 1][0]['s'] if p < 604 else None
            rest = [m for m in range(l, last + 1) if m not in gl]
            if nxt_surah and by_page[p + 1][0]['a'] == 1:
                if l == last and len(rest) == 1 and nxt_surah not in (9,):
                    lines[idx] = {'k': 'h', 's': nxt_surah} if len([m for m in range(1,last+1) if m not in gl and m>l-1])==1 and lines[idx-1]['k']!='h' else {'k': 'b'}
                else:
                    lines[idx] = {'k': 'h', 's': nxt_surah}
            else:
                lines[idx] = {'k': 'e'}
    pages.append({'l': lines, 'm': max(widths)})

print('unsolved pages:', bad)
out = {
    'source': 'Line layout solved from KFGQPC Hafs v18 line data and font metrics',
    'upem': face.upem,
    'space': SPACE,
    'tokens': [v['t'] for v in verses],
    # Surah names with harakat, from the King Fahd data.
    'names': [next(x['sora_name_ar'] for x in kf if x['sora'] == n) for n in range(1, 115)],
    'pages': pages,
}
json.dump(out, open(OUT, 'w'), ensure_ascii=False, separators=(',', ':'))
print('written', OUT)
