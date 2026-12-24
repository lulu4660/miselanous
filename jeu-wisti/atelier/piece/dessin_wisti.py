# Le tableau accroché au mur : Wisti dessiné aux crayons gras, comme par un enfant. python3 dessin_wisti.py -> dessin_wisti.png
import os,math,numpy as np; from PIL import Image,ImageDraw,ImageFilter
W=os.path.dirname(os.path.abspath(__file__))+"/"; L,H=720,1000; K=2; rng=np.random.default_rng(12)
grain=np.array(Image.fromarray((rng.random((H*K//2,L*K//2))*255).astype(np.uint8)).resize((L*K,H*K),Image.BICUBIC),float)/255
im=np.ones((H*K,L*K,3))*np.array((250,241,220.))
def pose(masque,coul,dense=.86):      # le crayon gras n'accroche que les bosses du papier
    global im
    m=np.array(masque,float)/255; a=np.clip((grain-(1-dense))*4+.5,0,1)*m; im=im*(1-a[...,None])+np.array(coul,float)*a[...,None]
def plein(trace,coul,dense=.86): m=Image.new("L",(L*K,H*K)); trace(ImageDraw.Draw(m)); pose(m,coul,dense)
def trait(pts,coul,ep=7,dense=.8,tremble=2.2):
    p=[np.array(q,float) for q in pts]; q=[]
    for a,b in zip(p[:-1],p[1:]):
        n=max(2,int(np.linalg.norm(b-a)/1.6)); q+=[a+(b-a)*t/n for t in range(n)]
    q=np.array(q+[p[-1]]); e=np.cumsum(rng.normal(0,.36,(len(q),2)),0); e-=np.linspace(0,1,len(q))[:,None]*e[-1]; q=q+np.clip(e,-tremble*2,tremble*2)
    plein(lambda d:[d.ellipse([(x-r)*K,(y-r)*K,(x+r)*K,(y+r)*K],fill=255) for (x,y),r in zip(q,ep/2*(1+.14*np.sin(np.arange(len(q))*.05+rng.uniform(0,6))))],coul,dense)
def hachure(cont,coul,pas=9,ep=9,ang=.5,dense=.72):      # remplissage à grands traits, qui déborde un peu
    m=Image.new("L",(L*K,H*K)); d=ImageDraw.Draw(m); cont(d); m=np.array(m.filter(ImageFilter.MaxFilter(5)))>0; t=Image.new("L",(L*K,H*K)); d=ImageDraw.Draw(t); c,s=math.cos(ang),math.sin(ang)
    for u in np.arange(-1400,1400,pas):
        w=u+rng.normal(0,2); a=ang+rng.normal(0,.03); d.line([((L/2-s*w-1300*math.cos(a))*K,(H/2+c*w-1300*math.sin(a))*K),((L/2-s*w+1300*math.cos(a))*K,(H/2+c*w+1300*math.sin(a))*K)],fill=255,width=int(ep*K*rng.uniform(.7,1.25)))
    pose((np.array(t)*m).astype(np.uint8),coul,dense)
def el(x,y,rx,ry): return lambda d:d.ellipse([(x-rx)*K,(y-ry)*K,(x+rx)*K,(y+ry)*K],fill=255)
def po(*p): return lambda d:d.polygon([(x*K,y*K) for x,y in p],fill=255)
def arc(x,y,rx,ry,a,b,n=26): return [(x+rx*math.cos(math.radians(a+(b-a)*t/n)),y+ry*math.sin(math.radians(a+(b-a)*t/n))) for t in range(n+1)]
hachure(lambda d:d.rectangle([0,760*K,L*K,H*K],fill=255),(126,170,84),13,15,.12,.7)
[trait([(x,762+rng.uniform(-6,10)),(x+rng.uniform(-9,9),762-rng.uniform(22,46))],(92,142,66),6) for x in range(12,L,26)]
hachure(el(120,130,74,74),(246,190,50),9,10,.7,.85); [trait([(120+92*math.cos(a),130+92*math.sin(a)),(120+(126+12*(k%2))*math.cos(a),130+(126+12*(k%2))*math.sin(a))],(240,160,40),9) for k,a in enumerate(np.linspace(-.7,2.3,11))]
[(hachure(el(x,y,46*s,30*s),(150,196,226),9,9,.1,.55),hachure(el(x+44*s,y-14*s,50*s,36*s),(150,196,226),9,9,.1,.55),hachure(el(x+92*s,y,44*s,28*s),(150,196,226),9,9,.1,.55)) for x,y,s in((330,110,1.),(520,210,.8))]
N=(38,33,42); C=(74,62,84)      # le chat
trait([(505,770),(580,745),(622,680),(604,600),(560,575)],N,40,.93)
for f in(el(360,640,150,175),el(360,400,128,112),po((250,365),(240,215),(345,300)),po((470,365),(480,215),(375,300)),el(300,795,54,32),el(420,795,54,32)): plein(f,N,.90); hachure(f,C,15,5,1.1,.42)
plein(po((268,322),(262,254),(312,298)),(214,130,130),.8); plein(po((452,322),(458,254),(408,298)),(214,130,130),.8)
for x in(310,410): plein(el(x,398,33,37),(240,214,60),.97); plein(el(x,400,13,29),(20,16,22),1); plein(el(x-8,384,7,8),(255,255,250),1); trait(arc(x,398,33,37,0,360),(24,20,26),5,.95,1.)
plein(po((346,440),(374,440),(360,456)),(226,128,128),.97); trait(arc(342,456,18,14,0,150),(214,200,210),4,.9,.8); trait(arc(378,456,18,14,30,180),(214,200,210),4,.9,.8)
for s in(-1,1): [trait([(360+s*44,450+k*9),(360+s*(150+8*k),430+k*24)],(236,232,238),4,.9,1.) for k in range(3)]
hachure(lambda d:(el(560,350,24,24)(d),el(600,350,24,24)(d),po((538,362),(622,362),(580,412))(d)),(222,70,74),7,8,.9,.9)      # un cœur
def mot(x,y,t,c,e):      # « WISTI », tracé à la main
    G=dict(W=[[(0,0),(14,60),(28,18),(42,60),(56,0)]],I=[[(8,0),(8,60)]],S=[[(38,8),(20,0),(4,12),(12,28),(32,34),(38,48),(20,60),(0,52)]],T=[[(0,0),(44,0)],[(22,0),(22,60)]]); la=dict(W=70,I=26,S=52,T=56)
    for ch in t: [trait([(x+u*e,y+v*e+rng.normal(0,2)) for u,v in g],c,10,.92,1.2) for g in G[ch]]; x+=la[ch]*e
mot(205,872,"WISTI",(206,74,58),1.18)
a=im+(grain[...,None]-.5)*9; Image.fromarray(np.clip(a,0,255).astype(np.uint8)).resize((L,H),Image.LANCZOS).save(W+"dessin_wisti.png")
