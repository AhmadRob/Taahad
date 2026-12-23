"""Builds assets/quran/tafsir.json: Tafsir al-Muyassar (King Fahd Complex),
one text per verse in Mushaf order. Source: spa5k/tafsir_api (QUL #38).
Usage: python tools/tafsir.py hafsData_v18.json tafsir_api/tafsir/ar-tafsir-muyassar out.json"""
import json, os, sys
data, base, out = sys.argv[1:4]
kf = json.load(open(data))
texts = []
for x in kf:
    f = f"{base}/{x['sora']}/{x['aya_no']}.json"
    texts.append(json.load(open(f))['text'].strip() if os.path.exists(f) else '')
json.dump({'source': 'Tafsir al-Muyassar, King Fahd Complex (QUL)', 'text': texts},
          open(out, 'w'), ensure_ascii=False, separators=(',', ':'))
