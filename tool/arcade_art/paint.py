"""After Hours art for the Arcade cards: brushed metal, slate and glass, painted pixel by pixel.
Everything is in card units (588 x 533, y down). Run it with run.py."""
import sys, math, numpy as np
from scipy.ndimage import gaussian_filter as blur, map_coordinates, distance_transform_edt as edt
from PIL import Image, ImageDraw, ImageFont
CW,CH=588,533; SS=2
rng=np.random.default_rng(7); _T=512
def _tile(s): t=blur(np.random.default_rng(s).standard_normal((_T,_T)),1.0,mode='wrap'); return ((t-t.mean())/t.std()).astype(np.float32)
TILES=[_tile(i) for i in range(6)]
def rgb(h): return np.array([(int(h[i:i+2],16)/255)**2.2 for i in(1,3,5)],np.float32)
W_,M,V,B,SI=(rgb(c) for c in('#f3edff','#ff2fd8','#8a35ff','#2a62ff','#c3b6ee'))
PK,LB=rgb('#ff8af0'),rgb('#6ab0ff')
class P:
    def __init__(s,w,seed=1):
        s.k=w/CW; s.w=w; s.h=round(CH*s.k); y,x=np.mgrid[0:s.h,0:s.w].astype(np.float32); s.X=(x+.5)/s.k; s.Y=(y+.5)/s.k; s.c=np.zeros((s.h,s.w,3),np.float32)+rgb('#08070c'); s.seed=seed; s.glow=np.zeros_like(s.c)
    # noise -------------------------------------------------------------
    def n(s,u,v,t=0): return map_coordinates(TILES[t%6],[(v*3.1+t*37.7+s.seed*11.3)%_T,(u*3.1+t*91.1+s.seed*23.9)%_T],order=1,mode='wrap')
    def rot(s,a,ox=0,oy=0): c,q=math.cos(math.radians(a)),math.sin(math.radians(a)); x,y=s.X-ox,s.Y-oy; return x*c+y*q,-x*q+y*c
    def fbm(s,cell,a=0,st=1,o=7,g=.55,t=0,wx=0):
        u,v=s.rot(a); u=u/cell/st+wx; v=v/cell+wx; r=0; k=1; z=0
        for i in range(o): r=r+k*s.n(u,v,t+i); z+=k*k; u,v=u*2.03,v*2.03; k*=g
        return r/math.sqrt(z)
    def grain(s,a,t=0,f=1.0):
        """scratches along a direction, about 1 in the mean"""
        u,v=s.rot(a); g=.62*s.n(u/80,v/.55*f,t)+.32*s.n(u/34,v/.8*f,t+1)+.10*s.n(u/150,v/2.6*f,t+2); sc=np.clip(s.n(u/60+9,v/.7*f,t+3)-1.75,0,3)
        return np.clip(1+.24*g+.45*sc,.4,2.1)
    def spot(s,x,y,rx,ry,a=0): u,v=s.rot(a,x,y); return np.exp(-(u/rx)**2-(v/ry)**2)
    # stone --------------------------------------------------------------
    def slate(s,lights,cliffs=(),a=-38,amb=.05):
        """lights: (x,y,rx,ry,angle,colour,strength). cliffs: (x,y,angle,side) a break in the rock that stops the light on one side"""
        w=.28*s.fbm(150,a,1.4,4,t=2); hgt=1.0*s.fbm(210,a,1.7,10,.62,0,w)+.35*s.fbm(34,a+10,1.3,7,.72,3); st=np.zeros_like(hgt); cuts=[]
        for x,y,an,sd in cliffs:
            u,v=s.rot(an,x,y); e=v*sd+13*s.n(u/230,u*0+3.3,1)+5*s.n(u/70,u*0+7.7,2)+1.6*s.n(u/22,u*0+1.1,3)+.7*s.n(u/8,v*0+5.1,4); m=1/(1+np.exp(np.clip(-e/1.1,-50,50))); cuts.append(m); st+=m*2.2
        gy,gx=np.gradient(hgt*4.4); gx*=s.k; gy*=s.k; nz=1.55; L=np.sqrt(gx*gx+gy*gy+nz*nz)
        for i,(x,y,rx,ry,an,col,k) in enumerate(lights):
            la=math.radians(an+72); lx,ly=math.cos(la)*.86,math.sin(la)*.86; d=np.clip((-gx*lx-gy*ly+nz*.34)/L,0,1); m=s.spot(x,y,rx,ry,an)
            if i<len(cuts): m=m*(cuts[i]*.985+.015)
            sp=np.clip(d*1.45-.35,0,2)**1.7; s.c+=(m*k*.46*(sp*1.25+.06))[...,None]*col+(m*k*np.clip(d-.74,0,1)**2*3)[...,None]*(col*.45+W_*.55)
        for i,m in enumerate(cuts):
            ed=np.exp(-((m-.55)/.2)**2); q=lights[i]; mm=s.spot(q[0],q[1],q[2]*1.15,q[3]*2.0,q[4]); s.c+=(ed*mm*q[6]*.10*np.clip(.2+s.n(s.X/9,s.Y/9,4),0,2))[...,None]*(q[5]*.5+W_*.5)
        s.c+=(amb*np.clip(.18+.8*(-gx*.5-gy*.6)/L+.1,0,2))[...,None]*rgb('#7a72a0')*.28
    def beam(s,x,y,rx,ry,a,col,k): s.c+=(s.spot(x,y,rx,ry,a)*k*.50*s.grain(a,3)**1.4)[...,None]*col
    # shapes: a signed distance (inside > 0) and the way out ------------------
    def poly(s,p,r=0):
        p=np.array(p,np.float32); d=np.full(s.X.shape,1e9,np.float32); ins=np.zeros(s.X.shape,bool); nx=np.zeros_like(d); ny=np.zeros_like(d); ar=0
        for i in range(len(p)): a,b=p[i],p[(i+1)%len(p)]; ar+=a[0]*b[1]-b[0]*a[1]
        for i in range(len(p)):
            a,b=p[i],p[(i+1)%len(p)]; e=b-a; L=e@e; t=np.clip(((s.X-a[0])*e[0]+(s.Y-a[1])*e[1])/max(L,1e-9),0,1); qx=s.X-a[0]-t*e[0]; qy=s.Y-a[1]-t*e[1]; q=np.sqrt(qx*qx+qy*qy); o=np.array([e[1],-e[0]])/math.sqrt(max(L,1e-9))*(1 if ar>0 else -1); m=q<d; d=np.where(m,q,d); nx=np.where(m,o[0],nx); ny=np.where(m,o[1],ny)
            if a[1]!=b[1]: ins^=((a[1]>s.Y)!=(b[1]>s.Y))&(s.X<(b[0]-a[0])*(s.Y-a[1])/(b[1]-a[1])+a[0])
        return np.where(ins,d,-d),nx,ny
    def ell(s,cx,cy,rx,ry=None,a=0):
        ry=ry or rx; u,v=s.rot(a,cx,cy); r=np.sqrt((u/rx)**2+(v/ry)**2)+1e-6; g=np.sqrt((u/rx/rx)**2+(v/ry/ry)**2)+1e-6; d=(1-r)*r/g; gx,gy=u/rx/rx/g/r*r,v/ry/ry/g/r*r; c,q=math.cos(math.radians(a)),math.sin(math.radians(a)); return d,gx*c-gy*q,gx*q+gy*c
    def ann(s,cx,cy,rx,ry,w,a=0):
        o,nx,ny=s.ell(cx,cy,rx,ry,a); i,mx,my=s.ell(cx,cy,rx-w,ry-w*ry/rx,a); out=o<-i; return np.minimum(o,-i),np.where(out,nx,-mx),np.where(out,ny,-my)
    def mask(s,m):
        """a drawn silhouette (0..1 picture)"""
        i=m>.5; d=np.where(i,edt(i),-edt(~i)).astype(np.float32)/s.k; g=blur(d,1.6*s.k*.5); gy,gx=np.gradient(g); L=np.sqrt(gx*gx+gy*gy)+1e-6; return d,-gx/L,-gy/L
    def glyph(s,ch,font,size,cx,cy,rot=0,shear=0):
        z=2; im=Image.new('L',(s.w*z,s.h*z)); f=ImageFont.truetype(font,int(size*s.k*z)); ImageDraw.Draw(im).text((s.w*z/2,s.h*z/2),ch,font=f,fill=255,anchor='mm'); c,q=math.cos(math.radians(rot)),math.sin(math.radians(rot)); W2,H2=s.w*z/2,s.h*z/2; dx,dy=cx*s.k*z,cy*s.k*z
        im=im.transform(im.size,Image.AFFINE,(c+shear*q,q+shear*-c*0,W2-(c+shear*q)*dx-q*dy,-q,c,H2+q*dx-c*dy),Image.BICUBIC).resize((s.w,s.h),Image.LANCZOS); return s.mask(np.asarray(im,np.float32)/255)
    def union(s,*f):
        d,nx,ny=f[0]
        for e,a,b in f[1:]: m=e>d; d=np.where(m,e,d); nx=np.where(m,a,nx); ny=np.where(m,b,ny)
        return d,nx,ny
    def cover(s,d): return np.clip(d*s.k+.5,0,1)
    def over(s,m,col): s.c=s.c*(1-m[...,None])+col*m[...,None]
    # light and metal --------------------------------------------------------
    def shadow(s,d,dx=14,dy=18,r=16,k=.85): m=np.roll(s.cover(d),(round(dy*s.k),round(dx*s.k)),(0,1)); s.c*=(1-k*blur(m,r*s.k))[...,None]
    def side(s,d,dx,dy,col,rim=V,n=22,k=.35):
        """the wall of a thick plate, seen below and to the right of its face"""
        full=np.zeros_like(d); dep=np.zeros_like(d)
        for i in range(n,0,-1):
            m=np.roll(s.cover(d),(round(dy*s.k*i/n),round(dx*s.k*i/n)),(0,1)); dep=np.where(m>full,i/n,dep); full=np.maximum(full,m); dep=np.where(m>.5,i/n,dep)
        s.over(full,col*(.35+.9*(1-dep))[...,None]*np.clip(1+.5*s.n(s.X/40,s.Y/40,2),.3,2)[...,None]); e=full*(1-np.roll(full,(-round(1.0*s.k),-round(.8*s.k)),(0,1))); s.c+=(e*k*.38*np.clip(.2+1.0*s.n(s.X/90,s.Y/90,4),.03,2))[...,None]*rim
    def metal(s,f,spots,a=-38,base=.055,tint=SI,bevel=9,edge=1.0,conic=None,g=1.0,lit=(-.55,-.83),bv=1.0,c0=None,ga=None):
        """a face of dark brushed metal: spots (x,y,rx,ry,angle,colour,strength) are its highlights; conic: (cx,cy,[(deg,width,colour,strength)]) for turned pieces"""
        d,nx,ny=f; m=s.cover(d); gr=s.grain(a,0,g) if conic is None else s.turned(conic[0],conic[1]); col=(base*.62*gr)[...,None]*tint*np.clip(1+.4*s.n(s.X/120,s.Y/120,5),.4,1.8)[...,None]
        near=np.zeros_like(col)
        for x,y,rx,ry,an,cc,k in spots: q=s.spot(x,y,rx,ry,an); q=.36*q+.72*q**4; col+=(q*k*gr**1.9)[...,None]*cc; near+=(s.spot(x,y,rx*1.2,ry*1.2,an)*min(k,1.6)*.6)[...,None]*(cc*.6+W_*.4)
        if conic:
            th=np.degrees(np.arctan2(s.Y-conic[1],s.X-conic[0]))
            for dg,wd,cc,k in conic[2]: q=np.exp(-(((th-dg+180)%360-180)/wd)**2); q=.34*q+.70*q**4; col+=(q*k*gr**1.8)[...,None]*cc; near+=(np.exp(-(((th-dg+180)%360-180)/(wd*1.25))**2)*min(k,1.6)*.5)[...,None]*(cc*.6+W_*.4)
        if bevel:
            b=np.clip(1-d/bevel,0,1)*(d<bevel); up=np.clip(nx*lit[0]+ny*lit[1],0,1); dn=np.clip(-(nx*lit[0]+ny*lit[1]),0,1); al=np.clip(.75+.55*s.n(s.X/70,s.Y/70,1),.15,2)
            fc=(.025+up**2.4*.50*al*bv)[...,None]*SI+(dn**1.6*.16*al*bv)[...,None]*(V*.6+M*.4)+near*(.22*bv); fc*=(.8+.25*gr)[...,None]; t=np.clip((bevel-d)*s.k+.5,0,1); col=col*(1-t[...,None])+fc*t[...,None]
        def ln(at,wd,k): q=np.exp(-((d-at)/wd)**2)*k; up=np.clip(nx*lit[0]+ny*lit[1],-1,1); return (q*(.07+.40*np.clip(up,0,1)**1.6))[...,None]*(SI*.5+W_*.5)+q[...,None]*near*.85
        hair=ln(.6,.7,1.15*edge)+(ln(bevel,.6,.8*edge) if bevel else 0); col+=hair; s.over(m,col); s.glow+=(hair*m[...,None])*.16+np.clip(col-.6,0,3)*m[...,None]*.35
    def turned(s,cx,cy): r=np.sqrt((s.X-cx)**2+(s.Y-cy)**2); q=r+1e-3; cx_,sy_=(s.X-cx)/q,(s.Y-cy)/q; g=.6*s.n(r/.8,cx_*.5+sy_*.3,0)+.45*s.n(r/1.9,sy_*.6,1)+.35*s.n(r/.5,cx_*.9,2); return np.clip(1+.20*g,.4,1.9)
    def line(s,pts,w,col,k=1,halo=9,hk=.5):
        d=np.full(s.X.shape,1e9,np.float32)
        for a,b in zip(pts[:-1],pts[1:]): ex,ey=b[0]-a[0],b[1]-a[1]; L=ex*ex+ey*ey+1e-9; t=np.clip(((s.X-a[0])*ex+(s.Y-a[1])*ey)/L,0,1); d=np.minimum(d,np.hypot(s.X-a[0]-t*ex,s.Y-a[1]-t*ey))
        q=np.clip((w/2-d)*s.k+.5,0,1); s.c=s.c*(1-q[...,None]*.9)+(q*k)[...,None]*(col*.5+W_*.5); h=np.exp(-(d/halo)**2)*hk*k; s.c+=h[...,None]*col*.6
    def ball(s,cx,cy,R,tint=SI,l=M,r=B,k=1.0,brush=True):
        d,nx,ny=s.ell(cx,cy,R); u,v=(s.X-cx)/R,(s.Y-cy)/R; q=np.clip(u*u+v*v,0,1); z=np.sqrt(1-q); gr=s.grain(-35,1) if brush else 1.0
        key=np.clip(u*-.52+v*-.62+z*.59,0,1); col=((.018+.10*key+.95*key**9)*k*gr)[...,None]*tint+((np.clip(key,0,1)**60)*1.8)[...,None]*W_
        fr=(1-z)**2.4; col+=(fr*np.clip(-u*.9+v*.35,0,1)*1.5)[...,None]*l+(fr*np.clip(u*.95+v*.25,0,1)*1.6)[...,None]*r+(fr*np.clip(-v,0,1)*.45)[...,None]*V+(np.exp(-((u*.5+v*.75-.62)/.13)**2)*.10*z)[...,None]*V
        s.over(s.cover(d),col); e=np.exp(-((d-.8)/1.0)**2)*s.cover(d+.5); s.c+=(e*(.12+.5*np.clip(-ny*.8-nx*.5,0,1)))[...,None]*SI; s.glow+=np.clip(col-.8,0,3)*s.cover(d)[...,None]*.5
    def done(s,out,w):
        g=s.glow; s.c+=blur(g,(3*s.k,3*s.k,0))*.40+blur(g,(11*s.k,11*s.k,0))*.38+blur(g,(38*s.k,38*s.k,0))*.22
        v=1-.42*np.clip(((s.X/CW-.5)**2+(s.Y/CH-.45)**2)*2.2,0,1); c=s.c*v[...,None]; c=np.where(c>.62,.62+(1-np.exp(-(c-.62)/.38))*.38,c); l_=c.mean(-1,keepdims=True); c=np.clip(l_+(c-l_)*1.02,0,1)**(1/2.2); im=Image.fromarray((c*255+.5).astype(np.uint8)).resize((w,round(w*CH/CW)),Image.LANCZOS); im.save(out,quality=86,method=6)
def rnd(p,r=26,n=10):
    o=[]; N=len(p)
    for i in range(N):
        a,b,c=(np.array(q,float) for q in(p[i-1],p[i],p[(i+1)%N])); u=(a-b)/np.linalg.norm(a-b)*min(r,np.linalg.norm(a-b)*.48); v=(c-b)/np.linalg.norm(c-b)*min(r,np.linalg.norm(c-b)*.48)
        for k in range(n+1): t=k/n; o.append(tuple((b+u)*(1-t)**2+b*2*t*(1-t)+(b+v)*t*t))
    return o
ART={}
def art(f): ART[f.__name__]=f; return f
@art
def flash(s):
    s.slate([(120,170,150,38,-40,rgb('#a63af0'),1.5),(505,330,170,34,-26,rgb('#8a2fe8'),1.3)],[(120,196,-40,-1),(505,352,-26,-1)])
    p=[(326,48),(489,12),(373,160),(477,155),(212,398),(302,232),(180,251)]; f=s.poly(p); s.shadow(f[0]); s.side(f[0],7,9,rgb('#1a0a38'),M,k=.8)
    s.metal(f,[(262,152,70,20,-52,SI,1.35),(262,152,24,60,38,W_,.5),(402,42,46,17,-20,W_,1.5),(300,300,56,17,-52,W_,1.35),(430,165,60,12,-10,V,.35),(240,360,40,14,-55,M,.5)],a=-56,base=.05,bevel=9)
    for q,hot,a0 in (([(489,12),(373,160),(312,192),(408,62)],[(368,122,16,44,38,1.5),(452,48,12,40,38,.45)],38),([(477,155),(212,398),(216,381),(300,300),(437,172)],[(300,312,14,60,47,.7),(400,210,14,50,47,.45)],47),([(180,251),(302,232),(286,223),(208,238)],[(222,244,40,8,-9,.9)],-9),([(330,190),(477,155),(437,170),(322,196)],[(420,170,40,6,-12,.5)],-12)):
        d=s.poly(q)[0]; m=s.cover(d); g_=s.grain(a0+90,1); c_=(.028*g_)[...,None]*rgb('#8a6ad0')
        for x,y,rx,ry,an,k in hot: h=s.spot(x,y,rx*1.5,ry,an); c_=c_+(h*k*.55*g_)[...,None]*(M*.45+V*.6)+(h**5*k*.55)[...,None]*PK
        s.over(m,c_); e=np.exp(-((d-.5)/.7)**2)*m; s.c+=(e*.22)[...,None]*(SI*.6+M*.5); s.glow+=np.clip(c_-.5,0,3)*m[...,None]*.5
@art
def catch(s):
    s.beam(70,40,330,34,-24,rgb('#b01fc8'),.55); s.beam(20,95,260,14,-24,rgb('#6a14b0'),.4); s.beam(560,355,240,26,-24,rgb('#9a22e8'),.6); s.slate([(480,90,200,60,-24,rgb('#4a4a8a'),.18)])
    c=(306,212); 
    for rx,ry,w,cn,sd in((192,186,34,[(-122,22,PK,1.25),(-150,16,M,.9),(172,24,M,.35),(150,15,M,1.5),(-28,20,LB,1.7),(0,24,B,1.1),(-75,24,SI,.3),(48,20,W_,1.25),(75,22,SI,.5),(108,20,V,.3)],(13,13)),(104,101,27,[(-125,26,M,.9),(-160,20,M,.45),(150,30,V,.5),(-20,26,rgb('#6a4bff'),1.0),(55,22,rgb('#7a4bff'),1.0),(100,24,V,.45),(-70,22,V,.4)],(10,10))):
        f=s.ann(c[0],c[1],rx,ry,w,-20); s.shadow(f[0],16,18,13,.8); s.side(f[0],*sd,rgb('#1c1040'),V,k=1.1); s.metal(f,[],conic=(c[0],c[1],cn),base=.055,tint=rgb('#a294d8'),bevel=3.2)
    f=s.ell(c[0]-4,c[1]-2,40); s.shadow(f[0],11,12,9,.8); s.side(f[0],8,8,rgb('#120c20'),SI,k=.3); s.metal(f,[],conic=(c[0]-4,c[1]-2,[(-140,20,W_,1.0),(40,20,W_,.95),(-60,16,SI,.55),(120,16,SI,.55),(-100,8,SI,.2)]),base=.10,bevel=2)
@art
def swipe(s):
    s.beam(40,20,360,62,-38,rgb('#b81aa0'),.42); s.slate([(455,60,150,22,-38,rgb('#7a78b0'),.55),(560,200,150,22,-38,rgb('#3a3a8a'),.5)],[(455,80,-38,-1)])
    a=[(60,146),(243,18),(197,89),(415,85),(361,142),(186,153),(168,219)]; b=[(168,283),(232,203),(416,200),(418,147),(542,233),(358,338),(402,273)]
    f=s.poly(a); s.shadow(f[0]); s.side(f[0],4,12,rgb('#1a0a26'),M,k=.7); s.metal(f,[(105,150,70,34,-36,M,1.15),(150,196,34,20,-60,M,.9),(205,100,26,80,28,W_,.95),(180,70,30,30,-36,SI,.6),(300,112,40,26,-36,SI,.10),(345,110,10,60,38,V,1.1),(365,100,5,60,38,PK,.6)],a=-42,base=.06,bevel=3.4)
    f=s.poly(b); s.shadow(f[0]); s.side(f[0],5,12,rgb('#0a0e2c'),B,k=.8); s.metal(f,[(330,232,24,80,28,W_,.95),(300,240,60,60,0,SI,.12),(225,238,9,60,38,V,.8),(192,262,34,14,-52,M,.75),(490,226,60,40,20,B,1.1),(410,290,60,24,-30,B,1.3),(455,190,34,34,0,SI,.5)],a=-42,base=.06,bevel=3.4)
@art
def stop(s):
    s.slate([(75,85,125,52,-34,rgb('#a9a2c8'),.95),(560,70,110,60,-34,rgb('#a02ad8'),1.15),(520,340,120,34,-34,rgb('#7a22c0'),.8),(530,240,90,30,-34,rgb('#5a5a90'),.35)],[(75,128,-34,-1),(560,120,-34,-1)]); c=(320,196); R=192
    f=s.ell(c[0],c[1],R); s.shadow(f[0],12,18,18,.9); s.side(f[0],5,12,rgb('#100c18'),SI,k=.35); g=s.ann(c[0],c[1],R,R,22); s.metal(g,[],conic=(c[0],c[1],[(-160,34,W_,.75),(-100,30,SI,.55),(-60,26,SI,.25),(20,26,SI,.4),(48,11,M,1.6),(60,14,V,.7),(105,24,SI,.45),(150,26,W_,.8)]),base=.10,bevel=6)
    f=s.ell(c[0],c[1],R-22); s.metal(f,[],conic=(c[0],c[1],[(-128,15,SI,.34),(-118,7,W_,.12),(-52,16,SI,.10),(52,20,SI,.42),(92,13,W_,.55),(112,20,SI,.30),(10,16,SI,.05),(170,20,SI,.07)]),base=.03,bevel=0,edge=.4); d=f[0]; s.c*=(1-.75*np.exp(-((d-1)/7)**2)*s.cover(d))[...,None]
    r=np.hypot(s.X-c[0],s.Y-c[1]); th=(np.degrees(np.arctan2(s.X-c[0],-(s.Y-c[1])))+360)%360; t=np.clip((r-(R-62))*s.k,0,1)*np.clip((R-28-r)*s.k,0,1)*np.clip((th-2)*3,0,1)*np.clip((80-th)*3,0,1); lum=.38+.75*np.exp(-((th-26)/17)**2)+.3*np.clip(s.n(th/2.2,r*0,2),-1,2)*.5; q=lum[...,None]*(V*.62+M*.42); s.over(t*.96,q); s.glow+=q*t[...,None]*.35
    for i in range(24):
        a=math.radians(i*15); big=i%2==0; L,w=(30,7.4) if big else (21,2.2); r1=R-31; x,y=math.sin(a),-math.cos(a); q=[(c[0]+x*(r1-L)+y*w/2,c[1]+y*(r1-L)-x*w/2),(c[0]+x*r1+y*w/2,c[1]+y*r1-x*w/2),(c[0]+x*r1-y*w/2,c[1]+y*r1+x*w/2),(c[0]+x*(r1-L)-y*w/2,c[1]+y*(r1-L)+x*w/2)]; f=s.poly(q); s.shadow(f[0],2,3,2,.7); s.over(s.cover(f[0]),(rgb('#e9d8ea')*(.95 if big else .45))*np.clip(.72+.35*(s.Y<c[1]),0,1.1)[...,None])
    a=math.radians(28); x,y=math.sin(a),-math.cos(a); f=s.poly([(c[0]+y*5.5,c[1]-x*5.5),(c[0]+x*158+y*2.2,c[1]+y*158-x*2.2),(c[0]+x*158-y*2.2,c[1]+y*158+x*2.2),(c[0]-y*5.5,c[1]+x*5.5)]); m=s.cover(f[0]); s.c+=(np.exp(np.minimum(f[0],0)/9)*.42)[...,None]*M; s.over(m,(W_*.75+PK*.35)*np.clip(.45+f[0]/3,.4,1.15)[...,None]); s.glow+=(m*.7)[...,None]*M; f=s.ell(c[0],c[1],7.5); s.over(s.cover(f[0]),rgb('#4a4358')*np.clip(.5+f[0]/5,0,2)[...,None])
@art
def shade(s):
    s.slate([(150,90,170,62,-38,rgb('#b02ac8'),.85),(70,240,130,50,-38,rgb('#5a1a80'),.55),(560,330,110,24,-38,rgb('#4a4a90'),.4)],[]); base=[(262,26),(464,32),(352,204),(120,194)]
    for dx,dy,hot,mid,sp,rim in((68,152,LB,B,[(410,310,60,46,-38,1.25),(300,330,70,30,0,.4),(470,210,40,60,20,.45)],LB),(6,80,rgb('#a08aff'),rgb('#6a2aff'),[(300,238,70,34,-30,.95),(420,140,40,60,30,.55),(180,250,60,24,0,.45)],rgb('#b48aff')),(0,0,PK,rgb('#e62ac8'),[(268,96,40,120,38,1.25),(268,96,90,60,0,.45),(330,180,50,26,-20,.75)],PK)):
        f=s.poly(rnd([(x+dx,y+dy) for x,y in base],38)); s.shadow(f[0],4,30,16,.85); s.side(f[0],2,17,mid*.22+rgb('#0a0814'),rim,k=.8,n=30); s.metal(f,[(x+0,y,rx,ry,a,hot if i==0 else mid,k) for i,(x,y,rx,ry,a,k) in enumerate(sp)],a=-38,base=.17,tint=mid,bevel=2.2,edge=1.3)
@art
def glow(s):
    c=(304,182); R=171; hz=338; fl=np.clip((s.Y-hz)/ (CH-hz),0,1)*(s.Y>hz); per=np.clip(s.Y-hz,1,None); wx=(s.X-c[0])/ (1+per*.012); w=s.n(wx/120,np.log(per)*7,1)+.7*s.n(wx/52,np.log(per)*13,2)+.5*s.n(wx/20,np.log(per)*24,3)
    lane=np.exp(-((s.X-c[0])/(150+per*.5))**2); near=np.exp(-((s.Y-(hz+14))/44)**2); s.c+=((s.Y>hz)*(np.clip(w*.45+.22,0,3)**1.8*(lane*near*1.15+.03*near+.09*lane)))[...,None]*rgb('#b050ff'); s.c+=((s.Y>hz)*np.clip(w-1.1,0,2)*lane*near*.5)[...,None]*PK; s.c+=(np.exp(-((s.Y-hz)/16)**2)*(.02+.16*np.exp(-((s.X-c[0])/210)**2))*.4)[...,None]*V; s.c+=(s.spot(c[0],c[1]+30,330,260)*.010)[...,None]*V
    s.c*=(1-.85*s.spot(c[0],hz+6,120,9))[...,None]
    d,nx,ny=s.ell(c[0],c[1],R); m=s.cover(d); u,v=(s.X-c[0])/R,(s.Y-c[1])/R; r=np.sqrt(u*u+v*v)+1e-6; th=np.arctan2(v,u); z=np.sqrt(np.clip(1-r*r,0,1)); col=np.zeros_like(s.c)+rgb('#07050d')*.8
    col+=(np.exp(-((v-.55-.10*u)/.30)**2)*np.exp(-((u-.15)/.55)**2)*.30*np.clip(1+.5*s.n(u*4+3,v*6,1),.2,2))[...,None]*rgb('#7a2aff'); col+=(np.clip(r-.55,0,1)**2*1.5*(.35+.65*np.clip(-u*.5+v*.7+.4,0,1)))[...,None]*rgb('#5a1fc0')
    # strands that hug the rim, bent light
    for k,(r0,am,ph,wd,st,cc) in enumerate([(.965,.006,.3,.010,1.0,rgb('#c878ff')),(.93,.016,1.7,.011,.85,rgb('#a040ff')),(.90,.022,3.0,.008,.6,PK),(.87,.03,.9,.012,.5,rgb('#8a3bff')),(.835,.035,4.2,.007,.45,rgb('#d08aff')),(.80,.045,2.4,.014,.28,rgb('#6a4bff'))]):
        rr=r0+am*np.sin(th*2+ph)+am*.6*np.sin(th*3-ph*1.7); a=np.clip(.30+.70*np.sin(th*2+ph*2.1)+.45*s.n(u*2.2+k*3,v*2.2+k,k),0,1.6); col+=(np.exp(-((r-rr)/wd)**2)*a*st)[...,None]*cc+(np.exp(-((r-rr)/(wd*5))**2)*a*st*.10)[...,None]*cc
    # the ribbon: a silk of light, folded
    S=lambda x,ph=0:.055+.0*x-(.30*np.sin((x-.10)*np.pi*.93+ph)*(1-.10*np.abs(x))+.10*x)
    base=S(u); wid=.03+.22*np.exp(-((u+.18)/.42)**2)+.10*np.exp(-((u-.42)/.25)**2); t=(v-base)/wid; ins=np.exp(-np.clip(np.abs(u)-.86,0,1)**2/.004)
    silk=np.clip(1-np.abs(t-.35),0,1); fold=np.clip(.55+.5*s.n(u*2.2+t*.6,t*5.5+u*2,2)+.3*s.n(u*5,t*13+u*3,3),0,2.2); col+=(silk**.7*fold*.62*ins)[...,None]*rgb('#a628f0')+(silk**2*np.clip(fold-.8,0,2)*.7*ins)[...,None]*PK
    for off,ph,wd,st,cc in((0,0,.010,1.5,rgb('#ff9af6')),(.05,.05,.007,.8,rgb('#e060ff')),(.11,.10,.006,.7,rgb('#c050ff')),(.17,.02,.008,.55,PK),(-.03,-.07,.006,.6,rgb('#b060ff')),(.23,-.06,.005,.4,rgb('#a040ff'))):
        y=S(u,ph)+off*(wid/.25); a=np.clip(.65+.5*s.n(u*3+off*9,u*0+off*40,1),.1,1.7)*ins; q=np.exp(-((v-y)/wd)**2)*a*st; col+=q[...,None]*(cc*.75+W_*.25)+(np.exp(-((v-y)/(wd*6))**2)*a*st*.13)[...,None]*cc; s.glow+=(q*m*.35)[...,None]*cc
    for ux,sg in((.86,1),(-.86,-1)): # where it meets the glass it splits and climbs the rim
        y0=float(S(np.float32(ux)))
        for k,(sp,cv,st) in enumerate([(.30,1,1.0),(.22,-1,.8),(.42,1,.6),(.36,-1,.45),(.12,1,.7)]):
            q=np.clip((v-y0)*cv/sp,0,1); x=ux-sg*.17*(1-q)**2+sg*(.075*q); lim=((v-y0)*cv>-.004)&((v-y0)*cv<sp); a=(1-q)**.8*lim; col+=(np.exp(-((u-x)/(.009+.010*(1-q)))**2)*a*st)[...,None]*rgb('#e27aff')+(np.exp(-((u-x)/.05)**2)*a*st*.18)[...,None]*V
        col+=(np.exp(-((u-ux)/.07)**2-((v-y0)/.05)**2)*.55)[...,None]*PK
    # window light on the glass
    th2=th+math.radians(128); w1=np.exp(-((r-.74-.03*np.cos(th2*3))/.10)**4)*np.exp(-(((th2+np.pi)%(2*np.pi)-np.pi)/.36)**4); col+=(w1*(.10+.95*np.clip((r-.60)/.26,0,1)**1.5)*np.clip(1-.5*np.abs(((th2+np.pi)%(2*np.pi)-np.pi)/.5),0,1))[...,None]*(W_*.85+LB*.1)
    q=u*math.cos(.9)+v*math.sin(.9); p=-u*math.sin(.9)+v*math.cos(.9); col+=(np.exp(-((q-.78)/.045)**2-((p+.03)/.24)**2)*.85+np.exp(-((q-.69)/.10)**2-((p-.02)/.22)**2)*.22)[...,None]*(W_*.7+LB*.35); col+=(np.exp(-((r-.88)/.025)**2)*np.exp(-((th-.30)/.22)**2)*.7)[...,None]*LB; col+=(np.exp(-((r-.90)/.02)**2)*np.exp(-((th+2.75)/.16)**2)*.8)[...,None]*LB
    col+=(s.spot(c[0]-68,c[1]-44,7,5,-40)*.16)[...,None]*SI; s.over(m*.97,col); e=np.exp(-((d-.9)/1.1)**2); s.c+=(e*(.12+.45*np.clip(.5+np.sin(th*2+.8)*.6,0,1)))[...,None]*rgb('#d49aff'); s.glow+=np.clip(col-.7,0,3)*m[...,None]*.45
