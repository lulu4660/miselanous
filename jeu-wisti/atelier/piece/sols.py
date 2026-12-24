# Le parquet (point de Hongrie, image qui se répète) et le tapis aux poissons, dessinés à la main puis peints par pinceau.py.
import math,numpy as np,cv2; from pinceau import peint,crayon; from jardin import h,fondu
def parquet(N=2048,cols=6,lames=11):
    """1,2 m de côté : six colonnes de lames en chevrons."""
    rng=np.random.default_rng(6); y,x=np.mgrid[0:N,0:N].astype(np.float32); cw=N/cols; ph=N/lames; c=np.floor(x/cw).astype(int); fx=x/cw-c; mont=np.where(c%2==0,fx,1-fx)*cw*.86; q=(y+mont)/ph; r=np.floor(q).astype(int)%lames; fy=q-np.floor(q); num=c*lames+r
    tons=[h(k) for k in("#D79A5C","#CE8E50","#E2AC70","#C98549","#DBA367","#D29357","#BF7B45")]; t=np.array([tons[i] for i in rng.permutation(np.arange(cols*lames)%len(tons))])*rng.uniform(.95,1.05,(cols*lames,1)); im=t[num].astype(np.float32); ang=np.where(c%2==0,-math.atan(.86),math.atan(.86)).astype(np.float32)
    # veines du bois : elles suivent la lame
    lg=fx*1.32+rng.uniform(0,40,cols*lames)[num]; v=cv2.resize(cv2.GaussianBlur(rng.normal(size=(512,512)).astype(np.float32),(0,0),1.6),(2048,2048),interpolation=cv2.INTER_CUBIC); v/=v.std(); ve=v[((fy*.9+rng.uniform(0,8,cols*lames)[num])*230%2048).astype(int),(lg*42%2048).astype(int)]
    im=im*(1+.045*ve[...,None]); l=np.minimum(fy,1-fy)*ph*.76; b=np.minimum(fx,1-fx)*cw; im=im*(1+.10*np.exp(-((fy*ph*.76-7)/5)**2))[...,None]
    D=N//8; pad=lambda a:np.pad(a,((D,D),(D,D))+((0,0),)*(a.ndim-2),mode="wrap"); p=peint(pad(im),pad(num),[(24,5,1,0,.06,.05,.04),(12,6,.85,.03,.06,.05,.05),(5,8,.8,.06,.06,.04,.05)],pad(ang),graine=2,vague=.05)[D:-D,D:-D]
    # joints : un trait brun, plus ou moins appuyé ; à côté, un filet clair
    g=cv2.resize(np.pad(cv2.GaussianBlur(rng.normal(size=(64,64)).astype(np.float32),(0,0),1),0,mode="wrap"),(N,N)); g=np.clip(.74+g/g.std()*.22,.3,1); d=np.minimum(l,b); j=np.clip(1.4-d/3.1,0,1)*g; return fondu(p,h("#6E3F2A"),j*.80)
def tapis(W=2048,H=1729):
    """1,80 m sur 1,52 m : un champ crème, deux bandes, une ronde de petits poissons."""
    rng=np.random.default_rng(9); K=W/1.8; y,x=np.mgrid[0:H,0:W].astype(np.float32); X,Y=x/K,y/K; wob=lambda s,a:(lambda g:g/g.std()*a)(cv2.resize(cv2.GaussianBlur(rng.normal(size=(H//24,W//24)).astype(np.float32),(0,0),s),(W,H),interpolation=cv2.INTER_CUBIC)); d=np.minimum(np.minimum(X,1.8-X),np.minimum(Y,H/K-Y))+wob(2.5,.0022); im=np.ones((H,W,3),np.float32)*h("#F3E4C6")
    def bande(a,b,c): im[(d>=a)&(d<b)]=h(c)
    bande(0,.034,"#DE6350"); bande(.034,.046,"#F3E4C6"); bande(.046,.056,"#EBB23C"); bande(.066,.176,"#2F7F86"); bande(.186,.196,"#EBB23C"); bande(.206,.216,"#DE6350"); num=np.zeros((H,W),np.int32)
    def poisson(cx,cy,a,s,c1,c2):
        c,q=math.cos(a),math.sin(a); P=lambda l:np.array([((cx+(u*c-v*q)*s)*K*16,(cy+(u*q+v*c)*s)*K*16) for u,v in l]).astype(np.int32); corps=[(math.cos(t)*.62-.10,math.sin(t)*.30*(1-.25*math.cos(t))) for t in np.linspace(0,2*math.pi,40)]
        cv2.fillPoly(im,[P([(-.62,0),(-1.02,.30),(-.90,0),(-1.02,-.30)])],h(c2).tolist(),cv2.LINE_AA,4); cv2.fillPoly(im,[P(corps)],h(c1).tolist(),cv2.LINE_AA,4)
        for u in(.12,-.12,-.36): cv2.polylines(im,[P([(u+.05*math.sin(t),.20*math.cos(t)) for t in np.linspace(0,math.pi,9)])],False,h(c2).tolist(),max(2,int(s*K*.05)),cv2.LINE_AA,4)
        e=P([(.30,-.06)])[0]; cv2.circle(im,(int(e[0]),int(e[1])),int(s*K*.055*16),h("#2B2A33").tolist(),-1,cv2.LINE_AA,4)
    T=[("#F6E7C9","#EBB23C"),("#EBB23C","#F6E7C9"),("#EE8B72","#F6E7C9")]; m=.121; LX,LY=1.8-2*m,H/K-2*m; n=0
    for cote,(x0,y0,dx,dy,L) in enumerate(((m,m,1,0,LX),(1.8-m,m,0,1,LY),(1.8-m,H/K-m,-1,0,LX),(m,H/K-m,0,-1,LY))):      # la ronde
        k=max(1,round(L/.155))
        for i in range(k): t=(i+.5)*L/k; poisson(x0+dx*t,y0+dy*t,math.atan2(dy,dx)+rng.normal(0,.05),.052,*T[n%3]); n+=1
    # au milieu, des points et des tirets semés comme à la main
    for i in range(13):
        for j in range(11):
            cx,cy=.30+(i+(j%2)*.5)*.1,.29+j*.094
            if .26<cx<1.54 and .26<cy<H/K-.26:
                cx+=rng.normal(0,.006); cy+=rng.normal(0,.006); c=h(("#DE6350","#2F7F86","#EBB23C","#E9A58F")[(i*2+j)%4]).tolist(); a=rng.uniform(-.5,.5)+(j%2)*1.57; l=.013*rng.uniform(.8,1.2)
                cv2.line(im,(int((cx-l*math.cos(a))*K),int((cy-l*math.sin(a))*K)),(int((cx+l*math.cos(a))*K),int((cy+l*math.sin(a))*K)),c,int(.0085*K),cv2.LINE_AA)
    return peint(im,num,[(22,3.4,1,0,.05,.05,.04),(11,3.4,.95,.05,.06,.05,.05),(5.5,3.4,.95,.10,.07,.05,.05),(3,3.2,.95,.18,.05,.03,.04)],np.zeros((H,W),np.float32),graine=8,vague=.35)
