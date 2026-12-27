"""How much room each line of the Mushaf needs, measured from the page fonts.

Usage: python tool/line_room.py font_folder   (writes lib/data/line_room.dart)
"""
import json,io,sys,pathlib,urllib.request,numpy as np
from concurrent.futures import ThreadPoolExecutor,ProcessPoolExecutor
from fontTools.ttLib import TTFont
from PIL import Image,ImageDraw,ImageFont
root=pathlib.Path(__file__).resolve().parents[1]
P=json.load(open(root/'assets/quran/qpc2.json'))['pages']
F=pathlib.Path(sys.argv[1]);S=50
def get(n):
    f=F/f'p{n}.ttf'
    if f.exists() and f.stat().st_size>1000: return
    for k in range(5):
        try: f.write_bytes(urllib.request.urlopen(urllib.request.Request(f'https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v2/ttf/p{n}.ttf',headers={'User-Agent':'Taahad CI'}),timeout=60).read());return
        except Exception as e: err=e
    print('FAIL',n,err)
def page(n):
    raw=(F/f'p{n}.ttf').read_bytes();f=TTFont(io.BytesIO(raw));em=f['head'].unitsPerEm;h=f['hhea'];cm=f.getBestCmap();hm=f['hmtx']
    asc,desc=h.ascent/em,-h.descent/em
    L=[]
    W=[sum(hm[cm[ord(c)]][0] for w in l[1] for c in w[2] if c!=' ' and ord(c) in cm)/em if l[0]=='t' else 0 for l in P[n-1]]
    wide=max(W)
    for l,w in zip(P[n-1],W):
        if l[0]!='t': L.append(None);continue
        k=wide/w if w>.88*wide else 1
        fo=ImageFont.truetype(io.BytesIO(raw),S*k,layout_engine=ImageFont.Layout.BASIC)
        Wd=int(wide*S)+100;im=Image.new('L',(Wd,4*S));d=ImageDraw.Draw(im);x=Wd/2+w*k*S/2
        for wd in l[1]:
            for c in wd[2]:
                if c==' ' or ord(c) not in cm: continue
                x-=hm[cm[ord(c)]][0]/em*S*k;d.text((x,2.2*S),c,font=fo,fill=255,anchor='ls')
        a=np.asarray(im)>110;any_=a.any(0)
        top=np.where(any_,2.2*S-a.argmax(0),-999)/S;bot=np.where(any_,(4*S-a[::-1].argmax(0))-2.2*S,-999)/S
        L.append((top,bot))
    need=[]
    for i in range(len(L)-1):
        if L[i] and L[i+1]:
            v=L[i][1]+L[i+1][0];need.append((round(float(v.max()),2),i+2))
    tops=L[0][0].max() if L[0] else None;bots=L[-1][1].max() if L[-1] else None
    return n,asc,desc,(None if tops is None else round(float(tops),2)),(None if bots is None else round(float(bots),2)),need
if __name__=='__main__':
    with ThreadPoolExecutor(5) as e:list(e.map(get,range(1,605)))
    with ProcessPoolExecutor(2) as e:R=list(e.map(page,range(1,605),chunksize=20))
    print('metrics',{(round(r[1],3),round(r[2],3)) for r in R})
    t=sorted([(r[3],r[0]) for r in R if r[3]],reverse=True);b=sorted([(r[4],r[0]) for r in R if r[4]],reverse=True)
    print('first line top',t[:8],'median',t[len(t)//2]);print('last bottom',b[:8],'median',b[len(b)//2])
    a=sorted([(v,r[0],i) for r in R for v,i in r[5]],reverse=True);print('pairs',len(a),a[:15])
    for q in (1.4,1.5,1.55,1.6,1.65,1.68,1.7,1.75,1.8,1.9,2.0): print(q,'touching pairs',sum(v>q for v,_,_ in a),'pages',len({p for v,p,_ in a if v>q}))
    print('293',R[292])
    T={r[0]:{i:v for v,i in r[5] if v>=1.66} for r in R}
    head='''// Made by tool/line_room.py from the page fonts. Do not edit by hand.

/// Lines whose marks reach further towards the line above than on other
/// lines: page, then line (from 1), then the distance between the two
/// baselines, in letter sizes, at which they just touch.
const tightLines = <int, Map<int, double>>{
'''
    out=root/'lib/data/line_room.dart'
    out.write_text(head+''.join('  %d: {%s},\n'%(p,', '.join(f'{i}: {v:.2f}' for i,v in sorted(m.items()))) for p,m in sorted(T.items()) if m)+'};\n')
