# Fit the red/green lines of logo/logo-concept.png. Prints fitted lines and vertices as JSON
# to logo/src/concept_model.json.
import numpy as np, json
from PIL import Image
im = np.asarray(Image.open('logo/logo-concept.png').convert('RGB')).astype(int)
r,g,b = im[...,0],im[...,1],im[...,2]
red = (r>180)&(g<90)&(b<90)
green = (g>120)&(r<150)&(b<150)&(g>r+30)&(g>b+20)
rough = dict(T=(247,120),L=(42,323),P=(413.5,457.5),Q=(480.5,585.5),B=(231.5,715.5),
             C=(288,778),A1=(697,198),A2=(833,302),A3=(782,519))
dots = dict(P=(413.5,457.5),Q=(480.5,585.5),B=(231.5,715.5))
lines = ['T-L','T-P','P-Q','L-Q','P-A1','P-A2','P-A3','Q-A3','A1-Q','A2-B','P-B','P-C','B-Q','B-C']
def segdist(pts,a,b):
    a=np.array(a,float); b=np.array(b,float); d=b-a; L=np.linalg.norm(d); u=d/L
    rel=pts-a; t=rel@u; perp=np.abs(rel[:,0]*u[1]-rel[:,1]*u[0]); return t,perp,L
def collect(mask,a,b,others,band=4,endskip=22):
    ys,xs=np.nonzero(mask); pts=np.stack([xs,ys],1).astype(float)+0.5
    t,perp,L=segdist(pts,a,b); sel=(perp<band)&(t>endskip)&(t<L-endskip)
    u=np.subtract(b,a); u=u/np.linalg.norm(u)
    for (oa,ob) in others:
        v=np.subtract(ob,oa); v=v/np.linalg.norm(v)
        if abs(u[0]*v[1]-u[1]*v[0])<0.09: continue  # near-parallel: do not exclude
        _,op,_=segdist(pts,oa,ob); sel&=~(op<band+2)
    return pts[sel]
def fit(p):
    c=p.mean(0); u,s,vt=np.linalg.svd(p-c); return c, vt[0]
res={}
for ln in lines:
    a,b=ln.split('-'); A,B=rough[a],rough[b]
    others=[(rough[x.split('-')[0]],rough[x.split('-')[1]]) for x in lines if x!=ln]
    # exclude only lines that are not sharing an endpoint near-parallel... keep simple: all others
    pg=collect(green,A,B,others); pr=collect(red,A,B,others)
    p = pg if len(pg)>60 else pr
    c,d=fit(p)
    n=np.array([-d[1],d[0]]); resid=np.abs((p-c)@n)
    res[ln]=(c,d); print(f'{ln:6s} n_green={len(pg):4d} n_red={len(pr):4d} use={"g" if p is pg else "r"} rms={np.sqrt((resid**2).mean()):.2f}')
def inter(l1,l2):
    c1,d1=res[l1]; c2,d2=res[l2]
    M=np.array([d1,-d2]).T; t=np.linalg.solve(M,c2-c1); return c1+t[0]*d1
def dist(ln,p):
    c,d=res[ln]; n=np.array([-d[1],d[0]]); return float((np.array(p)-c)@n)
V={}
V['T']=inter('T-L','T-P'); V['L']=inter('T-L','L-Q'); V['A1']=inter('P-A1','A1-Q')
V['A2']=inter('P-A2','A2-B'); V['A3']=inter('P-A3','Q-A3'); V['C']=inter('B-C','P-C')
def lsq(k):
    A=[];bb=[]
    for ln,(c,d) in res.items():
        if k in ln.split('-'):
            n=np.array([-d[1],d[0]]); A.append(n); bb.append(n@c)
    return np.linalg.lstsq(np.array(A),np.array(bb),rcond=None)[0]
for k,p in dots.items():
    print('dot',k,'centre',p,'lsq',lsq(k).round(1)); V[k]=lsq(k)
for k,v in V.items(): print(k, v.round(1))
for ln in lines:
    a,b=ln.split('-'); print(f'{ln:6s} offset of ends from fitted line: {dist(ln,V[a]):+.1f} {dist(ln,V[b]):+.1f}')
print('P off T-Q line:', end=' ')
T,Q,P=V['T'],V['Q'],V['P']; d=(Q-T)/np.linalg.norm(Q-T); print(round(float((P-T)[0]*d[1]-(P-T)[1]*d[0]),2))
json.dump({k:[round(float(v[0]),1),round(float(v[1]),1)] for k,v in V.items()},open('logo/src/concept_vertices.json','w'),indent=1)
