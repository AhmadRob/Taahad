"""Mistakes of the sources, put right after tafsir.py. Run again after a rebuild.

As-Sa'di: on two verses his words were lost; they come from
quranenc.com/en/browse/arabic_saadi. (Where he explains some verses together,
each of them shows the whole passage, as in the book.)
Ibn Kathir: the end of al-Fatihah stood at the head of al-Baqarah, and 3:169
belongs to the passage after it, not before.

Usage: python tool/data/corrections.py assets/tafsir
"""
import html, json, re, sys, urllib.request

WHO = {'User-Agent': 'Taahad/1.4 (+https://ahmadrob.github.io/Taahad/)'}
LOST = {18: 99, 34: 6}


def page(s):
    ask = urllib.request.Request(
        f'https://quranenc.com/en/browse/arabic_saadi/{s}', headers=WHO)
    with urllib.request.urlopen(ask, timeout=60) as r:
        return r.read().decode()


def main(d):
    def load(b, s):
        return json.load(open(f'{d}/{b}_{s}.json', encoding='utf-8'))

    def save(b, s, x):
        with open(f'{d}/{b}_{s}.json', 'w', encoding='utf-8') as f:
            json.dump(x, f, ensure_ascii=False, separators=(',', ':'))

    for s, v in LOST.items():
        # One block for each verse he explains, whole, his words only.
        html_of = page(s)
        blocks = re.findall(
            r'data-aya="%d">.*?<div class="tfs__text"[^>]*>(.*?)</div>' % v,
            html_of, re.S)
        if not blocks:
            raise SystemExit(f'{s}:{v} is not on the page')
        blocks = [re.sub(r'\s+', ' ', html.unescape(re.sub('<[^>]*>', '', t)))
                  .strip() for t in blocks]
        text = '{%d} ' % v + blocks[0]
        if len(blocks) == 2:  # his proof, the rest of the verse, stands between
            words = re.search(r'data-aya="%d">.*?tfs__passage[^>]*>(.*?)<span' % v,
                              html_of, re.S).group(1).strip()
            text += ' {' + words + '}؛ ' + blocks[1]
        x = load('saadi', s)
        x['t'] = [t for t in x['t'] if not t.startswith('{%d} ' % v)] + [text]
        x['at'][v - 1] = len(x['t']) - 1
        save('saadi', s, x)
        print(s, v, text)

    fatihah, baqarah = load('kathir', 1), load('kathir', 2)
    first = baqarah['t'][baqarah['at'][0]]
    title = first.find('تَفْسِيرُ سُورَةِ الْبَقَرَةِ')
    cut = first.rfind('\n\n[', 0, title)
    if 0 < cut < title:
        fatihah['t'][fatihah['at'][6]] += '\n\n' + first[:cut].strip()
        baqarah['t'][baqarah['at'][0]] = first[cut:].strip()
        save('kathir', 1, fatihah)
        save('kathir', 2, baqarah)
    x = load('kathir', 3)
    x['at'][168] = x['at'][169]
    save('kathir', 3, x)


if __name__ == '__main__':
    main(sys.argv[1])
