"""Builds assets/tafsir/<id>_<surah>.json from spa5k/tafsir_api (QUL / quran.com texts).

Each file: {"t": [texts], "at": [text number for verse 1, 2, ...]}; verses
explained together share one text. Tafsir al-Muyassar opens each surah with an
introduction (its name and themes): that goes in "intro", once.

Usage: python tool/data/tafsir.py tafsir_api/tafsir assets/tafsir
"""
import json, os, sys

VERSES = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,8,3,9,5,4,7,3,6,3,5,4,5,6]
EDITIONS = {
    'muyassar': 'ar-tafsir-muyassar',
    'saadi': 'ar-tafsir-as-saadi',
    'kathir': 'ar-tafsir-ibn-kathir',
    'enmukhtasar': 'en-tafsir-al-mukhtasar',
    'enkathir': 'en-tafisr-ibn-kathir',
}
MARK = '[التفسير]'


def main(base, out):
    os.makedirs(out, exist_ok=True)
    for key, folder in EDITIONS.items():
        extra = 0
        for s, n in enumerate(VERSES, 1):
            texts, at, intro = [], [], ''
            for a in range(1, n + 1):
                f = f'{base}/{folder}/{s}/{a}.json'
                t = json.load(open(f))['text'].strip() if os.path.exists(f) else ''
                if MARK in t:
                    head, t = t.split(MARK, 1)
                    t = t.strip()
                    if a == 1:
                        intro = head.strip()
                    else:
                        extra += 1
                if not t and key == 'enmukhtasar':
                    at.append(-1)  # the source holds another verse's text here
                    continue
                if not t:  # explained with the verse before it
                    at.append(at[-1] if at else -1)
                    continue
                if t not in texts:
                    texts.append(t)
                at.append(texts.index(t))
            d = {'t': texts, 'at': at}
            if intro:
                d['intro'] = intro
            json.dump(d, open(f'{out}/{key}_{s}.json', 'w'), ensure_ascii=False, separators=(',', ':'))
            if -1 in at:
                print(key, s, 'no text for', [i + 1 for i, x in enumerate(at) if x < 0])
        print(key, 'extra introductions removed:', extra)


if __name__ == '__main__':
    main(*sys.argv[1:3])
