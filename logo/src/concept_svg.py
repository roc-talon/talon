# Write logo/src/concept-default.svg from the concept model (flat Roc purples).
import sys, numpy as np
sys.path.insert(0,'logo/src')
from concept_model import TRIS, pt
FILL = {'claw':'#9a66f7','back':'#4a1aa8','leg':'#7c38f5','toe3':'#a273f8','toe2':'#5b23d0','toe1':'#b994fa'}
polys=[(t,[pt(c) for c in t['corners']]) for t in TRIS]
allp=np.array([p for _,ps in polys for p in ps]); pad=1
x0,y0=np.floor(allp.min(0)-pad); x1,y1=np.ceil(allp.max(0)+pad)
f=lambda v:('%.1f'%v).rstrip('0').rstrip('.')
out=[f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{f(x0)} {f(y0)} {f(x1-x0)} {f(y1-y0)}">']
for t,ps in polys:
    c=FILL[t['id']]
    out.append(f'  <polygon points="{" ".join(f(p[0])+","+f(p[1]) for p in ps)}" fill="{c}" stroke="{c}" stroke-width="0.5" stroke-linejoin="round"/><!-- {t["name"]} -->')
out.append('</svg>')
open('logo/src/concept-default.svg','w').write('\n'.join(out)+'\n')
print('\n'.join(out))
