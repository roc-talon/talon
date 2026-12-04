# Concept model: vertices (fitted, concept_fit.py), lines, triangles. Writes
# concept_model.json, the overlay PNG, and a green-coverage check per line.
import json, numpy as np
from PIL import Image, ImageDraw
V = json.load(open('logo/src/concept_vertices.json'))
# P slides on segment T-Q: store t, P = T + t*(Q-T). Default t is the projection of the fitted P.
_T,_Q,_P=[np.array(V[k]) for k in 'TQP']
P_T = round(float((_P-_T)@(_Q-_T)/((_Q-_T)@(_Q-_T))),6)
V['P'] = [float(c) for c in _T + P_T*(_Q-_T)]
SLIDERS = {'P': {'on':['T','Q'], 't':P_T}}
LINES = {'TL':('T','L'),'TP':('T','P'),'PQ':('P','Q'),'LQ':('L','Q'),'PA1':('P','A1'),'PA2':('P','A2'),
         'PA3':('P','A3'),'QA3':('Q','A3'),'A1Q':('A1','Q'),'A2B':('A2','B'),'PB':('P','B'),'PC':('P','C'),
         'BQ':('B','Q'),'BC':('B','C')}
v=lambda k:{'v':k}; x=lambda a,b:{'x':[a,b]}
TRIS = [ # z-order: first is drawn first (bottom)
  dict(id='claw',  name='back claw', corners=[v('B'),v('C'),x('PC','BQ')]),
  dict(id='back',  name='back toe',  corners=[v('B'),x('PB','LQ'),v('Q')]),
  dict(id='leg',   name='leg',       corners=[v('T'),v('L'),v('Q')]),
  dict(id='toe3',  name='lower toe', corners=[v('P'),v('A3'),v('Q')]),
  dict(id='toe2',  name='middle toe',corners=[v('P'),v('A2'),x('A2B','PA3')]),
  dict(id='toe1',  name='upper toe', corners=[v('P'),v('A1'),x('A1Q','PA2')]),
]
def inter(l1,l2):
    a,b=[np.array(V[k]) for k in LINES[l1]]; c,d=[np.array(V[k]) for k in LINES[l2]]
    r=b-a; s=d-c; den=r[0]*s[1]-r[1]*s[0]; t=((c-a)[0]*s[1]-(c-a)[1]*s[0])/den; return a+t*r
def pt(c): return np.array(V[c['v']]) if 'v' in c else inter(*c['x'])
if __name__=='__main__':
    json.dump(dict(vertices=V,sliders=SLIDERS,lines=LINES,triangles=TRIS),open('logo/src/concept_model.json','w'),indent=1)
    im=np.asarray(Image.open('logo/logo-concept.png').convert('RGB')).astype(int)
    r,g,b=im[...,0],im[...,1],im[...,2]
    green=(g>120)&(r<150)&(b<150)&(g>r+30)&(g>b+20)
    # green coverage along each line, 20 bins
    from itertools import product
    gy,gx=np.nonzero(green)
    for ln,(a,bk) in LINES.items():
        A=np.array(V[a]);B=np.array(V[bk]); s=''
        for i in range(24):
            p=A+(B-A)*(i+0.5)/24
            near=((gx+0.5-p[0])**2+(gy+0.5-p[1])**2<2.5**2).any()
            s+='#' if near else '.'
        print(f'{ln:4s} {a:>2s} {s} {bk}')
    S=3
    base=Image.open('logo/logo-concept.png').convert('RGBA').resize((924*S,832*S))
    ov=Image.new('RGBA',base.size,(0,0,0,0)); d=ImageDraw.Draw(ov)
    cols=[(255,140,0),(0,160,255),(255,0,200),(0,200,120),(255,230,0),(0,255,255)]
    for t,c in zip(TRIS,cols):
        d.polygon([tuple(pt(k)*S) for k in t['corners']],fill=c+(120,))
    out=Image.alpha_composite(base,ov); d=ImageDraw.Draw(out)
    for ln,(a,bk) in LINES.items():
        d.line([tuple(np.array(V[a])*S),tuple(np.array(V[bk])*S)],fill=(0,0,255,255),width=2)
    for t in TRIS:
        for k in t['corners']:
            if 'x' in k:
                p=pt(k)*S; d.ellipse([p[0]-7,p[1]-7,p[0]+7,p[1]+7],outline=(255,0,0,255),width=3)
    for k,p in V.items():
        p=np.array(p)*S; d.ellipse([p[0]-6,p[1]-6,p[0]+6,p[1]+6],fill=(0,0,0,255)); d.text((p[0]+10,p[1]-30),k,fill=(0,0,0,255),font_size=36)
    out.convert('RGB').save('.tmp/concept-overlay-big.png')
    import os; os.makedirs('logo/.tmp-out',exist_ok=True)
    out.resize((924,832),Image.LANCZOS).convert('RGB').save('logo/.tmp-out/concept-overlay.png')
