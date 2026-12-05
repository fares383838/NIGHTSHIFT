"""Rebuild the four custom expressway wayfinding panels (no runtime fonts)."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
w,h=1024,256
out=Image.new('RGB',(1024,1024))
path='/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc'
regular='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
font=lambda sz,bold=True:ImageFont.truetype(path if bold else regular,sz,index=0)
for i in range(4):
    p=Image.new('RGB',(w,h))
    d=ImageDraw.Draw(p)
    base=[(35,24,71),(15,50,53),(41,43,47),(17,53,60)][i]
    accent=['#ad93ed','#73cbbc','#e4ac68','#93d5c7'][i]
    for y in range(h):
        c=tuple(int(a*(1.12-.33*y/h)) for a in base)
        d.line((0,y,w,y),fill=c)
    d.rounded_rectangle((14,14,w-15,h-15),radius=8,outline=accent,width=3)
    # Same wayfinding system across a toll gate, a tunnel, an operations
    # gallery and a bay crossing. Bars and route badges survive minification.
    d.rounded_rectangle((36,38,172,211),radius=18,fill=accent)
    tag=['ETC','B','03','→'][i]
    d.text((104,119),tag,anchor='mm',font=font(53 if len(tag)>1 else 91),fill=base)
    labels=[('東京港 本線料金所','TOKYO PORT     /     MAINLINE TOLL'),('東京港トンネル','TOKYO PORT TUNNEL'),('設備管理室','TUNNEL OPERATIONS   /   SERVICE'),('非常出口  →','EMERGENCY EXIT     /     120 m')]
    jp,en=labels[i]
    d.text((207,107),jp,font=font(82),anchor='lm',fill='#e8f1ed',stroke_width=0)
    d.rectangle((212,164,959,167),fill=accent)
    d.text((211,196),en,font=font(31,False),anchor='lm',fill='#dce6e5')
    out.paste(p,(0,i*h))
out.save(Path(__file__).resolve().parents[1]/'assets/wangan_portsigns.png',optimize=True)
