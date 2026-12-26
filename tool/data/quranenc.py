"""Builds assets/tafsir/<id>_<surah>.json from the QuranEnc.com API.

The words are kept exactly as published, footnote marks and all: their terms
allow no change. Stops if a single verse is missing, and prints each edition's
version, which goes under the text in the app (lib/data/tafsir_data.dart).

Each file: {"t": [texts], "at": [text number for verse 1, 2, ...]} and, when
the edition has footnotes, "n": [footnotes of each text, '' for none].

Usage: python tool/data/quranenc.py assets/tafsir id=key [id=key ...]
  e.g. saheeh=english_saheeh mukhtasar=arabic_mokhtasar
"""
import json, os, sys, time, urllib.request

from tafsir import VERSES

API = 'https://quranenc.com/api/v1/translations/list'
# Says who is asking; they refuse requests without a name.
WHO = {'User-Agent': 'Taahad/1.4 (+https://ahmadrob.github.io/Taahad/)'}
ONE = 'https://quranenc.com/api/v1/translation/sura/{}/{}'


def get(url):
    for n in range(4):
        try:
            ask = urllib.request.Request(url, headers=WHO)
            with urllib.request.urlopen(ask, timeout=60) as r:
                return json.load(r)
        except Exception:
            if n == 3:
                raise
            time.sleep(2 ** n)


def surah(key, s):
    rows = get(ONE.format(key, s))['result']
    if [int(r['aya']) for r in rows] != list(range(1, VERSES[s - 1] + 1)):
        raise SystemExit(f'{key} {s}: verses missing')
    if any(int(r['sura']) != s or not (r['translation'] or '').strip() for r in rows):
        raise SystemExit(f'{key} {s}: an empty or misplaced verse')
    texts, notes, at, seen = [], [], [], {}
    for r in rows:
        both = (r['translation'], r.get('footnotes') or '')
        # Only neighbours share a text: they were explained together.
        if not at or (texts[at[-1]], notes[at[-1]]) != both:
            texts.append(both[0])
            notes.append(both[1])
        at.append(len(texts) - 1)
    d = {'t': texts, 'at': at}
    if any(notes):
        d['n'] = notes
    return d


def main(out, jobs):
    versions = {x['key']: x for x in get(API)['translations']}
    for job in jobs:
        book, key = job.split('=')
        # Some tafsirs are served but not listed; their version is on the page
        # quranenc.com/en/browse/<key>.
        files = {s: surah(key, s) for s in range(1, 115)}  # all, or none
        for s, d in files.items():
            with open(f'{out}/{book}_{s}.json', 'w', encoding='utf-8') as f:
                json.dump(d, f, ensure_ascii=False, separators=(',', ':'))
        v = versions.get(key, {})
        print(book, key, 'version', v.get('version'), v.get('last_update'))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2:])
