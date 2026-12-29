"""The pictures of every game after the first six (those are in paint.py)."""
import math, os, numpy as np
from pathlib import Path
from paint import *
_ROOT=Path(__file__).parents[2]; ICON=os.environ.get('FLUTTER_ROOT','')+'/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'; SL=str(_ROOT/'assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf'); CL=str(_ROOT/'assets/fonts/ClashDisplay-Bold.otf')
def bg(s,i=0):
    L=[lambda:s.slate([(90,120,190,46,-38,rgb('#a63af0'),1.3),(520,350,170,36,-30,rgb('#7a2fe8'),1.1)],[(90,150,-38,-1),(520,374,-30,-1)]),
       lambda:(s.beam(40,30,340,60,-36,rgb('#b81aa0'),.55),s.slate([(520,250,160,34,-36,rgb('#4a4aa8'),.8)],[(520,280,-36,-1)])),
       lambda:s.slate([(70,80,150,54,-34,rgb('#a9a2c8'),.8),(545,90,120,60,-34,rgb('#a02ad8'),1.1),(530,350,120,34,-34,rgb('#5a2ae0'),.9)],[(70,124,-34,-1),(545,140,-34,-1)]),
       lambda:(s.beam(560,60,330,46,-30,rgb('#5a22d8'),.6),s.slate([(80,300,170,40,-34,rgb('#a028c8'),1.0)],[(80,332,-34,-1)])),
       lambda:s.slate([(500,60,190,50,-34,rgb('#c02ac8'),1.05),(60,260,150,46,-34,rgb('#3a3ad0'),.9)],[(500,98,-34,-1),(60,296,-34,-1)])]
    L[i%5]()
SPK=lambda x,y,r,c,k=1.0:[(x,y,r,r*.45,-40,c,k)]
def plate(s,f,spots,a=-40,side=(6,11),wall='#170c30',rim=V,base=.06,tint=SI,bevel=4,g=1.0): s.shadow(f[0]); s.side(f[0],*side,rgb(wall),rim,k=.8); s.metal(f,spots,a=a,base=base,tint=tint,bevel=bevel,g=g)
def tile(s,cx,cy,w,r=20,rot=0,tint=SI,spots=None,base=.07,k=1.0,h=None):
    h=h or w; c,q=math.cos(math.radians(rot)),math.sin(math.radians(rot)); p=[(cx+x*c-y*q,cy+x*q+y*c) for x,y in((-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2))]; f=s.poly(rnd(p,r)); s.shadow(f[0],7,11,9,.8); s.side(f[0],4,9,tint*.16+rgb('#08060f'),tint,k=.7); s.metal(f,spots if spots is not None else [(cx-w*.2,cy-h*.22,w*.5,h*.22,-40,tint*.6+W_*.4,k)],a=-40,base=base,tint=tint,bevel=2.6); return f
def lit(s,f,col,k=1.0): m=s.cover(f[0]); q=(col*.92+W_*.08)*np.clip(.34+f[0]/70,.25,.95)[...,None]*k*s.grain(-40,2)[...,None]; s.over(m,q); e=np.exp(-((f[0]-1)/1.2)**2)*m; s.c+=(e*.45)[...,None]*PK; s.glow+=q*m[...,None]*.40
def text(s,t,font,size,cx,cy,col=W_,k=1.0,rot=0,metal=None,halo=.0):
    f=s.glyph(t,font,size,cx,cy,rot)
    if metal: s.shadow(f[0],4,7,5,.8); s.side(f[0],3,6,rgb('#160c2c'),V,n=12,k=.5); s.metal(f,metal,a=-40,base=.10,bevel=2.4)
    else: m=s.cover(f[0]); s.over(m,col*k); s.glow+=(col*k)*m[...,None]*.35
    return f
def bar(s,x0,y0,x1,y1,w,tint=SI,l=.28,k=1.0,y=0,col2=V,w1=None):
    """a round rod"""
    L=math.hypot(x1-x0,y1-y0); a=math.degrees(math.atan2(y1-y0,x1-x0)); w1=w1 or w; nx,ny=-(y1-y0)/L,(x1-x0)/L; f=s.poly([(x0+nx*w/2,y0+ny*w/2),(x1+nx*w1/2,y1+ny*w1/2),(x1-nx*w1/2,y1-ny*w1/2),(x0-nx*w/2,y0-ny*w/2)]); u,v=s.rot(a,x0,y0); t=np.clip(v/(w/2),-1,1); lf=1 if (nx*-.5+ny*-.8)>0 else -1; q=t*lf; s.shadow(f[0],8,10,7,.75); sh=.05+.85*np.exp(-((q-.42)/.17)**2)+.16*np.exp(-((q-.1)/.4)**2)+.25*np.exp(-((q+.93)/.14)**2)*0; c=(sh*k*s.grain(a+90,2))[...,None]*tint+(np.exp(-((q+.86)/.2)**2)*.5)[...,None]*col2; m=s.cover(f[0]); s.over(m,c); s.glow+=np.clip(c-.6,0,3)*m[...,None]*.3; return f
def nm(n):
    def d(f): ART[n]=f; return f
    return d
CH=lambda c:chr(c)
@nm('number')
def _(s):
    bg(s,0)
    for t,x,y,w,r,tn,sp in(('3',408,262,176,9,rgb('#4a7aff'),LB),('2',288,170,184,-4,rgb('#8a4bff'),rgb('#c0a0ff')),('1',160,112,178,-13,rgb('#ff4ad8'),PK)): tile(s,x,y,w,28,r,tn,[(x-30,y-50,40,110,38,sp,1.1),(x+40,y+40,60,30,-38,tn,.6)],.13); text(s,t,CL,128,x,y+3,rot=r,metal=[(x-14,y-40,30,60,30,W_,1.5),(x+10,y+36,40,20,-40,W_,.8)])
@nm('clash')
def _(s):
    bg(s,3)
    for x,y,R,tn,h in((212,176,118,rgb('#ff35c8'),PK),(372,166,118,rgb('#2f6bff'),LB),(300,262,104,rgb('#8a35ff'),rgb('#c8a0ff'))): f=s.ell(x,y,R); s.shadow(f[0]); s.side(f[0],7,11,tn*.14+rgb('#08060f'),tn,k=.8); s.metal(f,[],conic=(x,y,[(-125,22,h,1.25),(52,20,h,.95),(-40,18,tn,.6),(140,18,tn,.6)]),base=.24,tint=tn,bevel=4)
@nm('pattern')
def _(s):
    bg(s,1)
    for t,x,y,w,tn,h in(('2',108,250,104,rgb('#4a6aff'),LB),('4',222,206,116,rgb('#7a35f0'),rgb('#c8a0ff')),('8',348,156,130,rgb('#c832d8'),PK),('?',484,98,142,SI,W_)): tile(s,x,y,w,22,-6,tn,[(x-w*.18,y-w*.25,w*.22,w*.6,38,h,1.05),(x+w*.25,y+w*.3,w*.4,w*.16,-38,tn,.6)],.13); text(s,t,CL,w*.72,x,y+2,rot=-6,col=rgb('#0b0714') if t=='?' else W_,k=.95)
    s.line([(70,344),(190,306),(330,262),(520,196)],3,PK,1.0,12,.35)
@nm('blink')
def _(s):
    bg(s,2)
    for r in range(3):
        for c in range(3):
            x,y=190+c*112,76+r*112
            if (r,c) in((0,1),(1,2),(2,0),(1,0)): f=s.poly(rnd([(x-48,y-48),(x+48,y-48),(x+48,y+48),(x-48,y+48)],18)); s.shadow(f[0],6,9,7,.7); s.side(f[0],4,8,V*.2,M,k=.8); lit(s,f,M*.5+V*.6 if (r+c)%2 else M*.85+V*.2,.95)
            else: tile(s,x,y,96,18,0,rgb('#7a70a8'),[(x-16,y-24,40,18,-40,SI,.7)],.05)
@nm('rule')
def _(s):
    bg(s,4)
    for x,y in((170,102),(306,82),(178,256),(442,232)): f=s.ell(x,y,60); s.shadow(f[0]); s.side(f[0],6,10,rgb('#140c26'),V,k=.7); s.metal(f,[],conic=(x,y,[(-130,20,W_,1.0),(48,18,SI,.8),(-40,16,V,.7),(130,16,M,.4)]),base=.10,bevel=4)
    p=[(312+92*math.sin(math.radians(a)),212-92*math.cos(math.radians(a))) for a in(12,132,252)]; f=s.poly(rnd(p,16)); s.shadow(f[0]); s.side(f[0],7,12,rgb('#2a0826'),M,k=1.0); s.metal(f,[(300,168,26,80,20,PK,1.5),(340,238,60,24,-38,M,1.0)],a=-40,base=.24,tint=M,bevel=6)
@nm('truefalse')
def _(s):
    bg(s,0); f=s.poly([(64,206),(108,160),(158,206),(262,72),(310,112),(162,296)]); plate(s,f,[(214,146,24,80,40,W_,1.4),(110,196,40,20,-50,SI,.8),(168,268,50,20,-50,B,1.1),(280,96,30,20,-40,LB,.7)],rim=B,wall='#0a1030',bevel=7)
    c=(428,196); q=[];
    for a in range(4):
        t=math.radians(45+90*a); u=(math.cos(t),math.sin(t)); v=(-u[1],u[0]); q+=[(c[0]+u[0]*118+v[0]*-25,c[1]+u[1]*118+v[1]*-25),(c[0]+u[0]*118+v[0]*25,c[1]+u[1]*118+v[1]*25),(c[0]+(u[0]+v[0])*25,c[1]+(u[1]+v[1])*25)]
    f=s.poly(q); plate(s,f,[(380,146,30,46,-45,PK,1.35),(470,238,40,28,45,M,1.1),(478,146,26,40,45,W_,.7)],rim=M,wall='#2a0826',base=.10,tint=rgb('#e060d8'),bevel=7)
@nm('echo')
def _(s):
    bg(s,3)
    for i,h in enumerate((90,170,250,318,232,300,150,80)): x=110+i*53; t=i/7; tn=M*(1-t)+B*t; hot=PK*(1-t)+LB*t; y=190; f=s.poly(rnd([(x-16,y-h/2),(x+16,y-h/2),(x+16,y+h/2),(x-16,y+h/2)],15)); s.shadow(f[0],6,9,7,.7); s.side(f[0],4,7,tn*.15,tn,k=.7); s.metal(f,[(x-4,y-h*.2,11,h*.34,8,hot,1.35),(x+2,y+h*.34,18,h*.12,0,tn,.9)],a=88,base=.26,tint=tn,bevel=3)
@nm('unscramble')
def _(s):
    bg(s,1)
    for t,x,y,r,tn,h in(('U',214,120,-12,SI,W_),('A',402,104,10,rgb('#c83ad8'),PK),('R',162,272,8,rgb('#5a6aff'),LB),('A',352,270,-7,rgb('#8a4bff'),rgb('#c8a0ff'))): tile(s,x,y,142,24,r,tn,[(x-26,y-40,30,80,36,h,1.0)],.10); text(s,t,CL,104,x,y+2,rot=r,col=rgb('#0b0714') if tn is SI else W_,k=.9)
@nm('dots')
def _(s):
    bg(s,2); r=np.random.default_rng(5); P_=[]
    for R in(62,54,48,44,40,36,32,30,26,24,22,20,18):
        for _k in range(400):
            x,y=r.uniform(80,510),r.uniform(40,350)
            if all(math.hypot(x-a,y-b)>R+q+7 for a,b,q in P_): P_.append((x,y,R)); break
    for i,(x,y,R) in enumerate(P_): f=s.ell(x,y,R); s.shadow(f[0],7,11,9,.7); s.ball(x,y,R,(SI,M*.7+SI*.3,B*.8+SI*.2,V*.7+SI*.3)[i%4],l=M if i%2 else V,r=B)
@nm('target')
def _(s):
    bg(s,4); c=(300,192)
    for R,w,tn,h in((180,30,SI,W_),(128,28,rgb('#b030d8'),PK)): f=s.ann(c[0],c[1],R,R,w); s.shadow(f[0]); s.side(f[0],8,11,rgb('#160c30'),V,k=.8); s.metal(f,[],conic=(c[0],c[1],[(-125,24,h,1.2),(50,20,h,1.0),(170,20,tn,.8),(-30,20,B,1.0)]),base=.10,tint=tn,bevel=4)
    p=[(-22,-74),(22,-74),(22,-22),(74,-22),(74,22),(22,22),(22,74),(-22,74),(-22,22),(-74,22),(-74,-22),(-22,-22)]; f=s.poly([(c[0]+x,c[1]+y) for x,y in p]); plate(s,f,[(284,150,20,60,30,W_,1.5),(340,214,40,20,-40,V,1.0),(270,230,30,20,-40,M,.8)],bevel=6)
@nm('rooftop')
def _(s):
    s.slate([(430,70,240,70,-30,rgb('#8a2ae8'),1.0)],[]); s.c+=(s.spot(420,130,190,170)*.10)[...,None]*V; f=s.ell(430,118,74); s.c+=(np.exp(np.minimum(f[0],0)/40)*.12)[...,None]*V; s.metal(f,[(405,92,50,40,-40,W_,1.1),(450,150,50,30,-40,V,.7)],a=-40,base=.16,bevel=3)
    for x0,x1,y,rm in((-20,196,300,M),(262,620,322,B)):
        f=s.poly([(x0,y),(x1,y),(x1,560),(x0,560)]); s.shadow(f[0],8,8,12,.8); s.metal(f,[(x0+60,y+20,160,26,0,SI,.5)],a=90,base=.05,bevel=3); m=s.cover(f[0]); wx=((s.X-x0)%34);wy=((s.Y-y-22)%38); w=m*(wx>10)*(wx<24)*(wy>4)*(wy<24)*(s.Y>y+22); on=(np.floor((s.X-x0)/34)*7+np.floor((s.Y-y-22)/38)*3)%5<2; s.c+=(w*on*.5)[...,None]*V+(w*~on*.02)[...,None]*SI; s.line([(x0,y),(x1,y)],3,rm,.9,12,.5)
    g=s.glyph(chr(0xf6b8),ICON,250,222,178,-6); plate(s,g,[(200,120,50,40,-40,W_,1.4),(250,220,60,30,-40,M,1.2),(180,220,40,20,-40,V,.9)],bevel=6,side=(5,8))
@nm('cricket')
def _(s):
    bg(s,0)
    for x in(296,358,420): bar(s,x,60,x,372,20)
    for x in(327,389): bar(s,x-32,56,x+32,56,11,tint=rgb('#ff6ae0'),col2=M)
    t=math.radians(24); ro=lambda x,y:(170+x*math.cos(t)-y*math.sin(t),196+x*math.sin(t)*-1*-1+y*math.cos(t)); ro=lambda x,y:(166+x*math.cos(-t)-y*math.sin(-t),190+x*math.sin(-t)+y*math.cos(-t)); a=ro(0,-190); b=ro(0,-70); bar(s,*a,*b,21,tint=rgb('#ff5ad8'),col2=V); f=s.poly(rnd([ro(-36,-78),ro(36,-78),ro(38,176),ro(-38,176)],14)); plate(s,f,[(ro(-8,-20)[0],ro(-8,-20)[1],22,90,-24+12,W_,1.4),(ro(10,120)[0],ro(10,120)[1],60,24,-24,V,.9),(ro(-10,60)[0],ro(0,60)[1],40,14,-24,SI,.4)],a=66,bevel=9)
    f=s.ell(398,296,72); s.shadow(f[0]); s.ball(398,296,72,rgb('#ff3ac0'),l=M,r=V)
    for o in(-5,5): s.line([(398+o+22*math.cos(q/9*1.5)-14,296+70*math.sin((q-9)/9*1.45)) for q in range(19)],2.2,rgb('#ffe6fa'),.8,4,.1)
@nm('archery')
def _(s):
    bg(s,4); c=(262,196)
    for R,tn,h,k in((178,SI,W_,.09),(142,rgb('#3a3450'),SI,.05),(106,rgb('#2f6bff'),LB,.2),(70,rgb('#e030d0'),PK,.24),(34,rgb('#ffd98a'),W_,.4)): f=s.ell(c[0],c[1],R); (s.shadow(f[0]),s.side(f[0],9,13,rgb('#140c26'),V,k=.8)) if R==178 else s.shadow(f[0],3,4,4,.5); s.metal(f,[],conic=(c[0],c[1],[(-128,20,h,1.1),(48,18,h,.8),(-35,16,tn,.6),(140,16,tn,.5)]),base=k,tint=tn,bevel=2.5)
    bar(s,270,190,500,56,9); f=s.poly([(262,195),(300,160),(306,184)]); plate(s,f,[(290,176,20,12,-30,W_,1.4)],bevel=2,side=(3,5))
    for sg in(-1,1): f=s.poly([(452,84),(470+16*sg*.5,74-(26 if sg<0 else -20)),(540+12*sg*.5,30-(26 if sg<0 else -22)),(512,49)]); plate(s,f,[(500,50,40,20,-30,PK,1.2)],tint=rgb('#d040e0'),base=.16,bevel=2.5,side=(4,6),rim=M)
def soccer(s,cx,cy,R):
    f=s.ell(cx,cy,R); s.shadow(f[0]); s.ball(cx,cy,R); u,v=(s.X-cx)/R,(s.Y-cy)/R; z=np.sqrt(np.clip(1-u*u-v*v,0,1)); D=np.stack([u,v,z],-1); ph=(1+5**.5)/2; V12=np.array([(0,a,b*ph) for a in(1,-1) for b in(1,-1)]+[(a,b*ph,0) for a in(1,-1) for b in(1,-1)]+[(b*ph,0,a) for a in(1,-1) for b in(1,-1)],float); V12/=np.linalg.norm(V12[0]); A=.42; Q=np.array([[math.cos(A),0,math.sin(A)],[0,1,0],[-math.sin(A),0,math.cos(A)]])@np.array([[1,0,0],[0,math.cos(.35),-math.sin(.35)],[0,math.sin(.35),math.cos(.35)]]); V12=V12@Q.T; dt=np.sort(D@V12.T.astype(np.float32),-1); mx,sec=dt[...,-1],dt[...,-2]; p=1/(1+np.exp(-(mx-.925)*260)); sm=np.exp(-((mx-sec)/.012)**2)*(mx<.925); m=s.cover(f[0]); s.c*=(1-.86*p*m)[...,None]; s.c*=(1-.7*sm*m)[...,None]; e=np.exp(-((mx-.925)/.006)**2)*m*z; s.c+=(e*.30)[...,None]*(PK*.6+SI*.4)
@nm('penalty')
def _(s):
    bg(s,1); m=((s.X>96)&(s.X<500)&(s.Y>70)&(s.Y<300)); g=np.minimum(np.abs((s.X-96)%24-12),np.abs((s.Y-70)%24-12)); g=np.exp(-((12-np.maximum(np.abs((s.X-96)%24-12),np.abs((s.Y-70)%24-12)))/.9)**2)*m; s.c*=(1-.45*m)[...,None]; s.c+=(g*.13*np.clip(.6+.6*s.n(s.X/90,s.Y/90),.1,2))[...,None]*(V*.6+SI*.4)
    bar(s,96,310,96,60,18); bar(s,500,310,500,60,18,col2=B); bar(s,88,64,508,64,18); soccer(s,330,238,112)
@nm('basketball')
def _(s):
    bg(s,4); c=(300,196);R=176; f=s.ell(*c,R); s.shadow(f[0]); s.ball(*c,R,rgb('#d8b8ff'),l=M,r=B); u,v=s.rot(-24,*c); u,v=u/R,v/R; m=s.cover(f[0]); q=np.sqrt(np.clip(1-u*u-v*v,0,1))+1e-3
    for cv in(v+.16*(1-u*u),u-.20*(1-v*v),np.hypot(u-1.32,v)-.86,np.hypot(u+1.32,v)-.86): gy,gx=np.gradient(cv); d=np.abs(cv)/(np.hypot(gx,gy)*s.k+1e-5)*1; s.c*=(1-.92*np.exp(-(d/4.2)**4)*m)[...,None]; e=np.exp(-((d-4.6)/.8)**2)*m; s.c+=(e*(.10+.6*s.spot(230,120,120,110)+.5*s.spot(180,280,90,90)))[...,None]*PK
@nm('goalkeeper')
def _(s):
    bg(s,2); g=s.glyph(chr(0xf02df),ICON,330,214,206,-10); plate(s,g,[(180,130,40,90,20,W_,1.35),(240,250,80,40,-40,V,1.1),(150,260,40,40,0,M,.8)],bevel=9,side=(8,12)); soccer(s,424,150,92)
@nm('carrom')
def _(s):
    bg(s,0); f=s.poly(rnd([(124,18),(478,18),(478,372),(124,372)],26)); plate(s,f,[(200,60,140,40,-40,W_,1.0),(420,340,120,40,-40,V,.9)],bevel=6,side=(9,13)); f=s.poly(rnd([(150,44),(452,44),(452,346),(150,346)],14)); s.metal(f,[(230,110,150,60,-40,V,.7),(400,300,120,50,-40,M,.5)],base=.05,tint=rgb('#8a70e8'),bevel=3)
    for x,y in((170,64),(432,64),(170,326),(432,326)): f=s.ell(x,y,21); s.over(s.cover(f[0]),rgb('#020104')); e=np.exp(-((f[0]-1)/1.2)**2); s.c+=(e*.3)[...,None]*M
    s.c+=(np.exp(-((np.hypot(s.X-301,s.Y-195)-92)/1.2)**2)*.3)[...,None]*V
    for x,y,tn,l in((301,195,M*.9,M),(301,143,SI,V),(346,169,rgb('#5a4bb8'),B),(346,221,SI,V),(301,247,rgb('#5a4bb8'),B),(256,221,SI,V),(256,169,rgb('#5a4bb8'),B)): f=s.ell(x,y,24); s.shadow(f[0],5,7,5,.8); s.side(f[0],3,5,tn*.15,tn,n=8,k=.5); s.metal(f,[],conic=(x,y,[(-130,24,tn*.4+W_*.6,1.2),(50,20,tn*.5+W_*.4,.9)]),base=.22,tint=tn,bevel=4)
@nm('kite')
def _(s):
    bg(s,3); p=[(346,18),(470,150),(330,318),(212,128)]; f=s.poly(p); s.shadow(f[0],20,24,18,.8); s.side(f[0],5,8,rgb('#1a0a30'),M,k=.8); s.metal(f,[(300,110,40,90,38,W_,1.2),(400,170,60,40,-40,M,1.2),(330,270,50,30,-40,V,1.2)],base=.08,bevel=6)
    f=s.poly([(346,18),(470,150),(341,140)]); s.metal(f,[(400,90,30,60,-42,PK,1.4)],base=.20,tint=M,bevel=3); f=s.poly([(341,140),(330,318),(212,128)]); s.metal(f,[(280,180,30,70,38,LB,1.3)],base=.18,tint=B,bevel=3); s.line([(346,18),(330,318)],2.4,W_,.8,6,.2); s.line([(212,128),(341,140),(470,150)],2.4,W_,.8,6,.2)
    t=[(330,318)]+[(330-i*12,318+22*math.sin(i*.62)+i*1.5) for i in range(1,22)]; s.line(t,2.6,M,1.0,9,.4)
    for i in(5,11,17): x,y=t[i]; f=s.poly([(x-15,y-11),(x,y),(x-15,y+11),(x+15,y+11),(x,y),(x+15,y-11)]); plate(s,f,[(x,y,16,10,0,PK,1.3)],tint=M,base=.2,bevel=1.5,side=(2,4))
@nm('bowling')
def _(s):
    bg(s,2); pr=[(0,-176),(24,-168),(33,-138),(28,-108),(24,-84),(30,-52),(54,20),(59,66),(42,146),(35,160),(0,162)]
    def cr(P_,n=8):
        o=[]
        for i in range(len(P_)-1):
            a,b,c,d=(np.array(P_[max(0,min(len(P_)-1,j))],float) for j in(i-1,i,i+1,i+2))
            for k in range(n): t=k/n; o.append(tuple(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3)))
        return o+[P_[-1]]
    pr=cr(pr); hw=np.array([(y,x) for x,y in pr])
    for cx,cy,k,r in((178,176,.88,-8),(398,176,.88,8),(286,186,1.04,0)):
        c,q=math.cos(math.radians(r)),math.sin(math.radians(r)); f=s.poly([(cx+k*(x*c-y*q),cy+k*(x*q+y*c)) for x,y in pr]+[(cx+k*(-x*c-y*q),cy+k*(-x*q+y*c)) for x,y in reversed(pr[1:-1])]); u,v=s.rot(r,cx,cy); w=np.interp(v/k,hw[:,0],hw[:,1])*k+1e-3; t=u/w; s.shadow(f[0]); sh=.05+.95*np.exp(-((t+.45)/.16)**2)+.20*np.exp(-((t+.1)/.45)**2); col=(sh*s.grain(r+90,1)*np.clip(1.1-.25*(v/k/160),.5,1.4))[...,None]*SI+(np.exp(-((t-.9)/.17)**2)*.7)[...,None]*V+(np.exp(-((t+.97)/.08)**2)*.25)[...,None]*M
        for y0 in(-98,-80): b=np.exp(-((v/k-y0)/5.5)**6); col=col*(1-b[...,None])+(b*(.10+1.2*sh))[...,None]*M
        m=s.cover(f[0]); s.over(m,col); s.glow+=np.clip(col-.6,0,3)*m[...,None]*.3
    f=s.ell(414,284,88); s.shadow(f[0]); s.ball(414,284,88,rgb('#5a7aff'),l=V,r=B)
    for x,y in((392,250),(424,240),(416,270)): f=s.ell(x,y,9.5,8.5); s.over(s.cover(f[0]),rgb('#02020a')); s.c+=(np.exp(-((f[0]-.5)/.9)**2)*(s.Y>y)*.3)[...,None]*LB
@nm('darts')
def _(s):
    bg(s,0); c=(284,194); f=s.ell(*c,186); s.shadow(f[0]); s.side(f[0],9,13,rgb('#140c26'),V,k=.8); s.metal(f,[],conic=(*c,[(-128,30,W_,1.0),(52,24,SI,.8),(-20,18,B,1.0),(150,20,M,.9)]),base=.08,bevel=5); f=s.ell(*c,162); s.over(s.cover(f[0]),rgb('#040308')); r=np.hypot(s.X-c[0],s.Y-c[1]); th=(np.degrees(np.arctan2(s.Y-c[1],s.X-c[0]))+369)%360; k=np.floor(th/18).astype(int)%2; e=np.minimum(th%18,18-th%18)*np.pi/180*r; tr=s.turned(*c); gl=.10+1.05*np.exp(-(((np.degrees(np.arctan2(s.Y-c[1],s.X-c[0]))+128+180)%360-180)/26)**2)+.7*np.exp(-(((np.degrees(np.arctan2(s.Y-c[1],s.X-c[0]))-50+180)%360-180)/24)**2)
    for r0,r1,a_,b_ in((20,86,SI,rgb('#1a1530')),(88,100,M,B),(102,144,SI,rgb('#1a1530')),(146,158,M,B)): m=np.clip((r-r0)*s.k,0,1)*np.clip((r1-r)*s.k,0,1)*np.clip((e-.9)*s.k,0,1); q=np.where(k[...,None]==0,a_,b_)*(gl*tr*(.75 if a_ is SI else 1.0))[...,None]; q=q+(m*.0)[...,None]; s.over(m,q)
    f=s.ell(*c,17); s.metal(f,[],conic=(*c,[(-128,30,LB,1.2)]),base=.3,tint=B,bevel=2); f=s.ell(*c,8); lit(s,f,M,1.0)
    bar(s,288,190,346,142,4,w1=9); bar(s,340,147,424,77,20); bar(s,420,80,462,45,8,tint=M,col2=V)
    for q in([(446,58),(470,-2),(530,-14),(498,22)],[(446,58),(506,62),(540,20),(498,22)]): f=s.poly(q); plate(s,f,[(490,24,40,24,-40,PK,1.2)],tint=rgb('#a040ff'),base=.2,bevel=3,side=(3,6),rim=M)
@nm('tabletennis')
def _(s):
    bg(s,1); c=(300,160); t=math.radians(32); ro=lambda x,y:(c[0]+x*math.cos(t)-y*math.sin(t),c[1]+x*math.sin(t)+y*math.cos(t)); f=s.poly(rnd([ro(-26,96),ro(26,96),ro(30,262),ro(-30,262)],10)); plate(s,f,[(*ro(-8,170),12,80,32,W_,1.3),(*ro(14,220),30,30,0,V,.8)],a=122,bevel=5)
    f=s.ell(*c,146); s.shadow(f[0]); s.side(f[0],8,12,rgb('#1c0a2c'),M,k=.9); s.metal(f,[],conic=(*c,[(-128,30,W_,1.0),(52,24,SI,.8),(-20,18,B,1.0),(150,20,M,.9)]),base=.10,bevel=4); f=s.ell(*c,133); s.metal(f,[(255,110,40,130,38,PK,1.35),(350,220,90,40,-38,M,.9)],base=.22,tint=M,bevel=2.4); f=s.ell(478,82,42); s.shadow(f[0]); s.ball(478,82,42)
@nm('freekick')
def _(s):
    bg(s,3); pts=[(500-430*q+190*q*(1-q)*0,60+ (330)*q-250*math.sin(q*math.pi)*.62) for q in np.linspace(0,1,40)]; pts=[(110+q*300,300-q*190-math.sin(q*3.14)*70) for q in np.linspace(0,1,40)]
    for w,c,k in((26,V,.25),(10,M,.6),(3,PK,1.1)): s.line(pts,w,c,k,14,.35)
    for i,x in enumerate((150,206,262)): g=s.glyph(chr(0xf034f),ICON,120,x-40,96+0*i,0); plate(s,g,[(x-50,70,30,40,-40,W_,.9),(x-30,120,40,20,-40,B,.9)],bevel=4,side=(4,7),base=.05)
    soccer(s,410,196,130)
@nm('car')
def _(s):
    s.slate([(500,70,200,50,-34,rgb('#c02ac8'),1.0),(70,120,170,50,-34,rgb('#3a3ad0'),.9)],[(500,108,-34,-1)]);
    for x0,x1 in((60,260),(300,300),(540,340)): pass
    f=s.poly([(150,150),(438,150),(560,540),(28,540)]); s.metal(f,[(294,180,220,30,0,V,.35)],a=90,base=.03,bevel=0,edge=.2)
    for a,b in(((150,150),(28,540)),((438,150),(560,540))): s.line([a,b],4,M if a[0]<200 else B,1.0,16,.6)
    for y0,y1,w in((170,196,4),(226,268,6),(320,390,9)): s.line([(294,y0),(294,y1)],w,W_,.6,8,.2)
    body=[(168,262),(176,214),(214,196),(246,130),(268,116),(320,116),(342,130),(374,196),(412,214),(420,262),(420,318),(400,330),(188,330),(168,318)]; f=s.poly(rnd(body,12)); plate(s,f,[(220,212,60,14,-14,W_,1.4),(350,300,80,30,-10,M,1.1),(230,300,70,24,0,V,.9),(294,124,40,8,0,PK,.8)],a=0,base=.09,tint=rgb('#d070e8'),bevel=5,side=(4,12),rim=M)
    f=s.poly(rnd([(254,138),(334,138),(356,194),(232,194)],8)); s.metal(f,[(262,156,20,40,30,LB,.8)],base=.04,tint=B,bevel=2)
    for x in(200,388): f=s.poly(rnd([(x-26,238),(x+26,238),(x+22,260),(x-22,260)],8)); lit(s,f,W_,1.0); s.c+=(s.spot(x,250,70,36)*.35)[...,None]*PK
    f=s.poly(rnd([(240,264),(348,264),(338,304),(250,304)],8)); s.over(s.cover(f[0]),rgb('#050309'));
    for y in(274,284,294): s.line([(250,y),(338,y)],1.6,SI,.35,2,.0)
    for x in(196,392): f=s.poly(rnd([(x-24,322),(x+24,322),(x+24,360),(x-24,360)],8)); s.over(s.cover(f[0]),rgb('#050309'))
def mesh(s,f,a,cell,col,k):
    m=s.cover(f[0])
    for q in(a,a+90): u,v=s.rot(q,0,0); d=np.abs((v+cell/2)%cell-cell/2); s.c+=(np.exp(-(d/.75)**2)*m*k)[...,None]*col
@nm('badminton')
def _(s):
    bg(s,4); c=(224,142); t=math.radians(-28)
    f=s.ell(c[0],c[1],118,140,-28); s.c*=(1-.5*s.cover(f[0]))[...,None]; mesh(s,f,-28,17,SI*.6+V*.4,.30); f=s.ann(c[0],c[1],122,144,15,-28); s.shadow(f[0]); s.side(f[0],6,9,rgb('#160c30'),V,k=.8); s.metal(f,[],conic=(*c,[(-128,24,W_,1.3),(52,22,SI,1.0),(-20,20,B,1.1),(150,20,M,1.1)]),base=.10,bevel=4)
    a=(c[0]+math.sin(-t)*146,c[1]+math.cos(t)*146); b=(c[0]+math.sin(-t)*268,c[1]+math.cos(t)*268); bar(s,*a,*b,15); d=(c[0]+math.sin(-t)*330,c[1]+math.cos(t)*330); bar(s,*b,*d,24,tint=M,col2=V)
    k=(430,196);
    for i in range(7): q=math.radians(-70+i*17-8); x,y=math.cos(q-1.0),math.sin(q-1.0); n_=(-y,x); tip=(k[0]+x*150,k[1]+y*150); f=s.poly([(k[0]+n_[0]*5,k[1]+n_[1]*5),(tip[0]+n_[0]*20-x*14,tip[1]+n_[1]*20-y*14),tip,(tip[0]-n_[0]*20-x*14,tip[1]-n_[1]*20-y*14),(k[0]-n_[0]*5,k[1]-n_[1]*5)]); s.shadow(f[0],4,6,5,.5); s.metal(f,[(k[0]+x*95,k[1]+y*95,20,50,30,W_ if i%2 else PK,1.1)],a=math.degrees(math.atan2(y,x)),base=.11,bevel=2.2)
    s.ball(k[0]-6,k[1]+14,34,M*.8+SI*.2,l=M,r=B)
@nm('javelin')
def _(s):
    bg(s,1); bar(s,70,318,500,80,17); f=s.poly([(560,42),(486,68),(504,100)]); plate(s,f,[(530,66,34,12,-30,W_,1.5)],bevel=5,side=(4,7)); bar(s,236,226,322,178,27,tint=M,col2=V)
    for i in range(4): a=(86+i*22-6,309-i*12.2); s.line([(a[0],a[1]-11),(a[0]+8,a[1]+8)],3,PK,.8,6,.2)
    f=s.poly([(60,324),(36,352),(92,330),(80,306)]); plate(s,f,[(60,330,30,12,-30,PK,1.3)],tint=M,base=.18,bevel=3,side=(3,5))
    for i,r in enumerate((40,74,108)): pass
@nm('longjump')
def _(s):
    bg(s,3); f=s.poly([(0,322),(210,322),(210,560),(0,560)]); s.metal(f,[(120,332,160,20,0,M,.7)],a=0,base=.06,bevel=3); s.line([(0,322),(210,322)],3,PK,.9,14,.5)
    f=s.poly([(210,344),(588,344),(588,560),(210,560)]); s.metal(f,[(430,360,200,24,0,V,.8)],a=0,base=.05,tint=rgb('#c9a8ff'),bevel=2); s.line([(210,344),(588,344)],2.5,V,.9,14,.5)
    for i in range(6): x=250+i*58; s.line([(x,350),(x,350+(26 if i%2 else 15))],2.4,LB,.9,6,.3)
    s.line([(196+q*330,316-math.sin(q*3.14)*236) for q in np.linspace(0,1,40)],3,PK,.8,14,.4)
    g=s.glyph(chr(0xf6b8),ICON,236,330,150,-24); plate(s,g,[(290,90,60,70,-40,W_,1.4),(380,200,70,34,-40,M,1.2),(270,220,50,30,-40,B,1.0)],bevel=7,side=(6,9))
@nm('golf')
def _(s):
    bg(s,4); f=s.ell(300,310,232,66); s.shadow(f[0],6,26,18,.9); s.side(f[0],2,26,rgb('#120a30'),V,n=34,k=.9); s.metal(f,[(200,290,120,24,-6,rgb('#c0a0ff'),1.0),(430,320,110,24,-6,B,1.1)],a=0,base=.16,tint=rgb('#7a4bff'),bevel=3); f=s.ell(372,302,34,11); s.over(s.cover(f[0]),rgb('#010103')); s.c+=(np.exp(-((f[0]-.5)/1.1)**2)*.5)[...,None]*PK; bar(s,372,302,372,14,8); f=s.poly([(368,16),(172,66),(224,88),(178,130),(368,138)]); s.shadow(f[0]); s.side(f[0],3,8,rgb('#2a0826'),M,k=.9); s.metal(f,[(300,60,34,80,30,PK,1.4),(220,86,40,30,-40,M,1.0)],a=-20,base=.20,tint=M,bevel=6); f=s.ell(214,276,46); s.shadow(f[0],6,16,10,.85); s.ball(214,276,46)
@nm('boxing')
def _(s):
    bg(s,2)
    for y,c in((44,M),(96,SI),(148,B)): bar(s,-10,y+16,600,y-10,9,tint=c*.6+SI*.4,col2=c)
    g=s.glyph(chr(0xf01c2),ICON,372,300,196,-6); h=s.poly(rnd([(206,92),(352,80),(362,190),(214,206)],12)); g=s.mask(np.maximum(s.cover(g[0]),s.cover(h[0]))); s.shadow(g[0],16,20,18,.9); s.side(g[0],9,13,rgb('#2a0826'),M,k=1.0); s.metal(g,[(250,130,44,110,30,PK,1.4),(360,240,90,40,-38,M,1.2),(290,320,90,20,0,V,1.1)],base=.18,tint=rgb('#f03ad0'),bevel=12)
@nm('kabaddi')
def _(s):
    bg(s,0); g=s.glyph(chr(0xf01c1),ICON,370,300,194,0); plate(s,g,[(200,130,60,90,30,LB,1.3),(230,250,60,40,-40,B,1.2),(400,130,60,80,30,PK,1.4),(400,260,60,40,-40,M,1.2),(300,170,40,60,30,W_,1.0)],bevel=8,side=(8,12),base=.07)
@nm('gully')
def _(s):
    bg(s,1); g=s.glyph(chr(0xf02df),ICON,250,196,250,-34); plate(s,g,[(170,210,50,60,-20,W_,1.3),(220,290,70,40,-40,V,1.1)],bevel=7,side=(7,10));
    for q in(.0,.12,.24): s.line([(540-q*60,20+q*120),(400-q*20,130+q*60)],3-q*6,PK,.6,10,.25)
    f=s.ell(350,164,92); s.shadow(f[0]); s.ball(350,164,92,rgb('#ff4ac8'),l=M,r=B)
    for o in(-7,7): s.line([(350+o+30*math.cos((q-9)/9*1.4)-18,164+90*math.sin((q-9)/9*1.45)) for q in range(19)],2.4,rgb('#ffe6fa'),.8,4,.1)
def packet(s,cx,cy,w,h,rot,tn,hot):
    c,q=math.cos(math.radians(rot)),math.sin(math.radians(rot)); R_=lambda x,y:(cx+x*c-y*q,cy+x*q+y*c); z=[(x,-h/2+(5 if i%2 else 0)) for i,x in enumerate(np.linspace(-w/2,w/2,15))]; z2=[(x,h/2-(5 if i%2 else 0)) for i,x in enumerate(np.linspace(w/2,-w/2,15))]; f=s.poly([R_(*p) for p in z+[(w/2-7,-h*.3),(w/2-3,0),(w/2-7,h*.3)]+z2+[(-w/2+7,h*.3),(-w/2+3,0),(-w/2+7,-h*.3)]]); s.shadow(f[0]); s.side(f[0],6,10,tn*.14,tn,k=.8); s.metal(f,[(*R_(-w*.24,-h*.1),w*.10,h*.42,rot+4,W_*.5+hot*.5,1.4),(*R_(w*.2,h*.22),w*.3,h*.14,rot-30,hot,.9)],a=rot+86,base=.22,tint=tn,bevel=6)
    for y in(-h/2+20,h/2-20): s.line([R_(-w/2+8,y),R_(w/2-8,y)],2,W_,.35,3,.0)
    text(s,'WE',CL,w*.40,*R_(0,-h*.10),rot=rot,k=1.0); text(s,'ME',CL,w*.40,*R_(0,h*.13),rot=rot,k=1.0)
def chip(s,cx,cy,R,r=0,sp=M):
    p=[(cx+(R*(1+.07*math.sin(5*a+r)))*math.cos(a+r),cy+(R*(1+.07*math.sin(5*a+r)))*.84*math.sin(a+r)) for a in np.linspace(0,2*math.pi,40,endpoint=False)]; f=s.poly(p); s.shadow(f[0],7,10,8,.75); s.side(f[0],3,6,rgb('#3a1a08'),rgb('#ffb040'),n=10,k=.6); s.metal(f,[(cx-R*.25,cy-R*.3,R*.7,R*.35,-38,rgb('#fff0b8'),1.1),(cx+R*.3,cy+R*.3,R*.6,R*.3,-38,rgb('#ff9a30'),.6)],a=-38,base=.42,tint=rgb('#ffb648'),bevel=3)
    for i in range(6): a=i*2.4+r; q=s.ell(cx+math.cos(a)*R*(.25+.09*i),cy+math.sin(a)*R*(.22+.07*i),R*.075); s.over(s.cover(q[0]),sp*.85)
@nm('weme-catch')
def _(s): bg(s,1); packet(s,296,236,190,262,0,rgb('#16b0b8'),rgb('#90fff4')); chip(s,120,110,52,0,rgb('#b8e04a')); chip(s,470,90,60,1.4,rgb('#ff4a1f')); chip(s,474,266,44,2.2,rgb('#b8e04a')); chip(s,110,280,40,.6,rgb('#ff4a1f'))
@nm('weme-pass')
def _(s):
    bg(s,3); c=(300,196); f=s.ann(*c,176,150,12); s.metal(f,[],conic=(*c,[(-128,24,W_,.9),(52,22,V,1.0),(-20,20,B,1.0),(150,20,M,1.0)]),base=.08,bevel=2)
    for i in range(6): a=math.radians(i*60-90); x,y=c[0]+170*math.cos(a),c[1]+144*math.sin(a); f=s.ell(x,y,38); s.shadow(f[0]); s.ball(x,y,38,(SI,M*.7+SI*.3,B*.7+SI*.3)[i%3],l=M,r=B)
    packet(s,300,196,118,158,-14,rgb('#e01838'),rgb('#ffb0b8'))
@nm('weme-pack')
def _(s):
    bg(s,0); c=(300,192)
    for i in range(9): a=math.radians(i*40+12); chip(s,c[0]+150*math.cos(a),c[1]+150*math.sin(a),38,i,rgb('#ff4a1f'))
    f=s.ell(*c,106); s.shadow(f[0]); s.side(f[0],8,12,rgb('#06240e'),rgb('#30e060'),k=.8); s.metal(f,[],conic=(*c,[(-128,24,W_,1.2),(52,22,rgb('#a0ffb8'),1.0)]),base=.12,bevel=8); f=s.ell(*c,92); s.metal(f,[(270,150,40,90,38,rgb('#b0ffc8'),1.0)],base=.30,tint=rgb('#20b850'),bevel=3); text(s,'WE',CL,66,300,166,rot=-12); text(s,'ME',CL,66,308,222,rot=-12)
@nm('weme-half')
def _(s):
    bg(s,2); chip(s,300,206,158,.4,rgb('#ff4a1f')); m=np.exp(-((s.X-300-(s.Y-206)*-.06)/7)**2)*(np.abs(s.Y-206)<150); s.c*=(1-.93*m)[...,None]; s.c+=(np.exp(-((np.abs(s.X-300-(s.Y-206)*-.06)-8)/1.6)**2)*(np.abs(s.Y-206)<128)*.6)[...,None]*rgb('#ffe8a0')
    f=s.poly([(386,-10),(428,-10),(424,250),(404,300),(388,250)]); plate(s,f,[(398,90,9,90,2,W_,1.5),(414,200,12,60,0,V,1.0)],a=90,bevel=6,side=(6,8)); f=s.poly(rnd([(380,-30),(434,-30),(432,62),(382,62)],10)); plate(s,f,[(396,20,12,50,0,PK,1.2)],tint=M,base=.16,bevel=5)
