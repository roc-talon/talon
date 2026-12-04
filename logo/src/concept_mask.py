# Masks of red, green and black pixels in logo/logo-concept.png, with zoomed crops for inspection.
import numpy as np
from PIL import Image
import sys
im = np.asarray(Image.open('logo/logo-concept.png').convert('RGB')).astype(int)
r,g,b = im[...,0],im[...,1],im[...,2]
red = (r>180)&(g<90)&(b<90)
green = (g>120)&(r<150)&(b<150)&(g>r+30)&(g>b+20)
black = (r<40)&(g<40)&(b<40)
out = np.full(im.shape,255,np.uint8)
out[red]=[230,0,0]; out[green]=[0,170,0]; out[black]=[0,0,0]
Image.fromarray(out).save('.tmp/concept-mask.png')
print(red.sum(), green.sum(), black.sum())
# black dot centres: simple flood fill
H,W=black.shape
seen=np.zeros_like(black)
for y,x in zip(*np.nonzero(black)):
    if seen[y,x]: continue
    st=[(y,x)]; seen[y,x]=1; pts=[]
    while st:
        cy,cx=st.pop(); pts.append((cy,cx))
        for dy in (-1,0,1):
            for dx in (-1,0,1):
                ny,nx=cy+dy,cx+dx
                if 0<=ny<H and 0<=nx<W and black[ny,nx] and not seen[ny,nx]:
                    seen[ny,nx]=1; st.append((ny,nx))
    if len(pts)>20:
        a=np.array(pts); print('dot', a[:,1].mean().round(1), a[:,0].mean().round(1), len(pts))
