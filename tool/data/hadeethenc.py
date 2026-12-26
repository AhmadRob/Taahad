"""Builds assets/hadith/explained.json from the HadeethEnc.com API: their
explanation of the hadiths the app shows (their number is `explained` in
lib/data/hadiths.dart), word for word. Only what they grade sahih.

Usage: python tool/data/hadeethenc.py assets/hadith/explained.json id [id ...]
"""
import json, sys, urllib.request

WHO = {'User-Agent': 'Taahad/1.4 (+https://ahmadrob.github.io/Taahad/)'}
ONE = 'https://hadeethenc.com/api/v1/hadeeths/one/?language={}&id={}'
KEEP = ('hadeeth', 'attribution', 'grade', 'explanation', 'hints')

out = {}
for i in sys.argv[2:]:
    for lang in ('ar', 'en'):
        ask = urllib.request.Request(ONE.format(lang, i), headers=WHO)
        with urllib.request.urlopen(ask, timeout=60) as r:
            d = json.load(r)
        if lang == 'ar' and d['grade'] != 'صحيح':
            raise SystemExit(f'{i} is not graded sahih')
        if not d['hadeeth'] or not d['explanation']:
            raise SystemExit(f'{i} {lang}: something is missing')
        out.setdefault(i, {})[lang] = {k: d[k] for k in KEEP}
json.dump(out, open(sys.argv[1], 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
