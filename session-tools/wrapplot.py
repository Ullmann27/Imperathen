import json,sys
from PIL import Image,ImageDraw
S=sys.argv[1]
W=420; sc=4000  # px per m -> 4 px per mm
img=Image.new('RGB',(W*4,W*2),'white'); d=ImageDraw.Draw(img)
for r,side in enumerate('LR'):
    for c,cl in enumerate([10,7,5,3]):
        pts=json.load(open(f'{S}/wrap/cloud-{side}-{cl}.json'))
        ox,oy=c*W+W//2,r*W+W//2
        d.rectangle([c*W,r*W,c*W+W-1,r*W+W-1],outline='gray')
        for g in range(-50,51,10):
            d.line([ox+g*4,r*W,ox+g*4,r*W+W],fill=(230,230,230)); d.line([c*W,oy+g*4,c*W+W,oy+g*4],fill=(230,230,230))
        for x,y,z in pts:
            # horizontal: y (along fingers), vertical: z (toward palm side) up
            col=(200,0,0) if abs(x)<0.012 else ((0,0,200) if x>0 else (0,150,0))
            px,py=ox+y*sc,oy-z*sc
            d.point((px,py),fill=col); d.point((px+1,py),fill=col)
        d.ellipse([ox-36,oy-36,ox+36,oy+36],outline='black')
        d.text((c*W+5,r*W+5),f'{side} closure {cl/10}  x->fingers(y), up=z; circle r=9mm; grid 10mm',fill='black')
        xs=[p[0] for p in pts]; d.text((c*W+5,r*W+20),f'x range {min(xs)*1000:.0f}..{max(xs)*1000:.0f} mm n={len(pts)}',fill='black')
img.save(f'{S}/wrap/cloud.png'); print('ok')
