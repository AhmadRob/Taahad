import json,urllib.request,io,sys
from fontTools.ttLib import TTFont
from PIL import Image,ImageDraw,ImageFont
P=json.load(open('assets/quran/qpc2.json'))['pages']; S=80
T=json.load(open('assets/quran/hafs.json'))['text']
for n in (250,254):
    raw=urllib.request.urlopen(urllib.request.Request('https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v2/ttf/p%d.ttf'%n,headers={'User-Agent':'x'})).read()
    f=TTFont(io.BytesIO(raw)); cm=f.getBestCmap(); em=f['head'].unitsPerEm; pf=ImageFont.truetype(io.BytesIO(raw),S,layout_engine=ImageFont.Layout.BASIC)
    im=Image.new('L',(1400,15*150),255); d=ImageDraw.Draw(im); rep=[]
    for i,l in enumerate(P[n-1]):
        if l[0]!='t': continue
        x=1360; ws=[]
        for w in l[1]:
            a=0
            for c in w[2]:
                if c==' ': continue
                k=f['hmtx'][cm[ord(c)]][0]/em; x-=k*S; a+=k; d.text((x,i*150+100),c,font=pf,fill=0,anchor='ls')
            ws.append((w[1],round(a,2)))
        rep.append((i+1,round(sum(a for _,a in ws),2),ws))
    im.save(f'out/p{n}.png'); open(f'out/p{n}.txt','w').write('\n'.join(map(str,rep)))
