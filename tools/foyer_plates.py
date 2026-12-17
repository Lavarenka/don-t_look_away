"""Generate the original meter artwork at twice the final resolution (Pillow, NumPy)."""
from pathlib import Path
import math
import numpy as np
from PIL import Image,ImageDraw,ImageFont
im=Image.new('RGB',(2048,2048),'#eadcb2')
draw=ImageDraw.Draw(im)
ink='#312723'
def label(x,y,caption,pt,col=ink,font="timesbd"):
    f=ImageFont.truetype(font+'.ttf',pt*2)
    draw.text((x*2,y*2),caption,fill=col,font=f,anchor='mm')
def radial(angle,r):
    return (1024+2*math.sin(angle)*r,1070-2*math.cos(angle)*r)
for j in range(61):
    a=(j/30-1)*1.054
    col=ink if j<48 else '#a22b18'
    draw.line([radial(a,461),radial(a,422 if j%10==0 else (430 if j%5==0 else 445))],fill=col,width=6 if j%5==0 else 4)
    if j%10==0:
        x,y=radial(a,385)
        label(x/2,y/2,str(j*5),39,col)
draw.arc((1024-930,1070-930,1024+930,1070+930),209.5,330.5,ink,5)
label(512,243,'V',93)
label(512,317,'~    50 Hz',30)
label(151,409,'M  4 2 1',30)
label(852,409,'1.5   ☆   2',31)
label(514,384,'№   467918',25)
draw.rectangle((0,1024,2048,1568),fill='#242423')
draw.rounded_rectangle((24,1045,2020,1545),radius=42,outline='#cdb388',width=9)
for i in range(3):
    label(148+i*225,647,'ЩР-3'[i] if i<2 else '3',112,'#e4d3ab')
label(838,595,'220 V',61,'#f1dfb4')
label(835,707,'1968 г.',49,'#dfcca5')
draw.line((1310,1051,1310,1540),fill='#ceb894',width=8)
draw.rectangle((0,1568,2047,2047),fill='#e3bb5a')
draw.rectangle((18,1584,2030,2030),outline=ink,width=14)
draw.polygon([(250,1610),(73,1999),(441,1999)],fill=ink)
draw.polygon([(251,1667),(122,1967),(390,1967)],fill='#e3bb5a')
draw.polygon([(241,1739),(284,1739),(248,1812),(294,1797),(230,1949),(248,1848),(212,1862)],fill='#952b1e')
label(623,905,'ОПАСНО',117,ink,'bahnschrift')
a=np.array(im).astype(float)
rng=np.random.default_rng(1911)
for n,scale in [(14,14),(112,10),(770,13),(2048,11)]:
    noise=Image.fromarray(rng.normal(0,scale,(n,n)).astype('f')).resize(im.size,Image.Resampling.BILINEAR)
    a+=np.asarray(noise)[:,:,None]
dst=Path(__file__).resolve().parents[1]/'models/foyer/plates.png'
Image.fromarray(np.clip(a,0,255).astype('uint8')).resize((1024,1024),Image.Resampling.LANCZOS).save(dst)
