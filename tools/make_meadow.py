"""Draws the pixel-art meadow in the welcome window, by day and by night. Needs numpy and Pillow."""
import numpy as np
from PIL import Image
from pathlib import Path
root=Path(__file__).resolve().parent.parent
W,H=240,176
Y,X=np.mgrid[0:H,0:W].astype(float)
B=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16-.47
dith=np.tile(B,(H//4+1,W//4+1))[:H,:W]
def hexs(s): return np.array([[int(c[i:i+2],16) for i in(0,2,4)] for c in s.split()],float)
def vnoise(sx,sy,seed):
    r=np.random.default_rng(seed); g=r.random((int(H/sy)+3,int(W/sx)+3))
    x=X/sx;y=Y/sy;i=x.astype(int);j=y.astype(int);u=x-i;v=y-j;u=u*u*(3-2*u);v=v*v*(3-2*v)
    return (g[j,i]*(1-u)+g[j,i+1]*u)*(1-v)+(g[j+1,i]*(1-u)+g[j+1,i+1]*u)*v
def puffs(img,cs,pal,d=.5,rough=0,seed=1,lit=(-.45,-.8)):
    """Lit balls joined together: clouds, bushes and tree tops."""
    best=np.full((H,W),-1e9);val=np.zeros((H,W));n=vnoise(3,2.4,seed)-.5
    for cx,cy,r in cs:
        dx=(X-cx)/r;dy=(Y-cy)/r;q=dx*dx+dy*dy+n*rough;m=q<1
        z=np.sqrt(np.clip(1-q,0,1))*r+(cy*.35)
        l=.5+.5*(dx*lit[0]+dy*lit[1])+.12*np.sqrt(np.clip(1-q,0,1))
        s=m&(z>best);best[s]=z[s];val[s]=l[s]
    m=best>-1e8;p=len(pal)
    k=np.clip(((val+n*rough*.9)*p+dith*d).astype(int),0,p-1)
    img[m]=pal[k][m]
def make(night):
    P=lambda a,b:hexs(b if night else a)
    img=np.zeros((H,W,3))
    sky=P('2F72D6 3A82E0 4793EA 5BA6F2 7ABBF7 A2D3FA','141B46 1C2558 28306B 3B3B7C 594A8B 8A5F95')
    k=np.clip((Y/118*6+dith*.28).astype(int),0,5);img[:]=sky[k]
    r=np.random.default_rng(5)
    if night:
        for _ in range(60):
            x,y=r.integers(0,W),r.integers(0,80)
            if x<130 and y>12: continue  # behind the words
            img[y,x]=[235,232,255] if r.random()<.5 else [150,150,205]
        m=(X-214)**2+(Y-24)**2<100;img[m]=[255,240,200];m2=m&((X-210)**2+(Y-21)**2<64);img[m2]=[255,249,226]
    far=P('86C2F5 97CDF8 A9D8FA BCE3FC','3A3C78 454585 525093 6460A2')
    near=P('8FC4EA ABD6F2 C6E7F8 E0F4FC F8FDFF','4B4886 625A9A 7D6FAD 9C88BE C2A6CC')
    puffs(img,[(20,112,14),(38,104,17),(60,110,15),(82,102,15),(100,110,14),(222,100,20),(238,88,20),(30,96,8),(52,99,8),(75,93,7),(228,72,9)],far,rough=.35,seed=11)
    puffs(img,[(126,112,17),(143,100,19),(156,82,19),(172,66,18),(188,78,18),(204,92,19),(220,108,20),(168,104,24),(190,108,24),(146,116,18),(112,118,11),(160,58,9),(180,51,9),(145,83,9),(131,97,8),(120,107,8),(196,78,9),(212,90,8),(150,98,9),(136,110,8)],near,rough=.35,seed=12)
    puffs(img,[(4,118,12),(18,114,12),(32,119,10),(10,107,6),(26,106,6)],near,rough=.35,seed=13)
    # hills
    def hill(y0,pal,seed,sc=(9,3),shade=0,gx=0):
        n=vnoise(*sc,seed)*.6+vnoise(3,1.5,seed+9)*.4
        m=Y>=y0;dep=np.clip((Y-y0)/26,0,1)
        k=np.clip(((n*1.05-.05-dep*shade+gx*(X/W-.5))*len(pal)+dith*.6).astype(int),0,len(pal)-1);img[m]=pal[k][m]
        e=m&(Y<y0+1.2);img[e]=pal[-1]
    hill(118+5*np.sin(X/31+1)+2*np.sin(X/11),P('5E9FA0 6BAEA2 7ABDA4','2A3563 303E6B 384873'),1)
    puffs(img,[(x,123+3*np.sin(x),5+2.4*np.sin(x*7)) for x in range(0,110,7)],P('2F6B52 3D8257 54995A 74B25F','16264B 1C3154 24405C 31545F'),rough=.5,seed=3)
    hill(127+4*np.sin(X/40+2.4),P('58A04D 6DB551 86C757 A0D662','1F4153 27505A 316060 3F7366'),4,(14,3))
    # doghouse
    def px(x0,y0,x1,y1,c): img[y0:y1,x0:x1]=c
    c=P('C9482F E5603A F58450 7A3B26 FFE9C4 E8C894 4A2417 FFF7E3','6B3050 84405A A05A66 43233F A98CA0 8A6F90 25162F C5A8B4')
    ox,oy=98,95
    px(ox+3,oy+13,ox+29,oy+34,c[4]);px(ox+23,oy+13,ox+29,oy+34,c[5])
    for j in range(17,34,5): px(ox+3,oy+j,ox+29,oy+j+1,c[5])
    for i in range(16):
        px(ox+15-i,oy+i,ox+17+i,oy+i+1,c[1]); px(ox+15-i,oy+i,ox+15-i+3,oy+i+1,c[2]); px(ox+15+i,oy+i,ox+17+i,oy+i+1,c[0])
        if i>4: px(ox+15-i+5,oy+i,ox+17+i-5,oy+i+1,c[4])
    m=((X-ox-15.5)**2+(Y-oy-22)**2<42)|((abs(X-ox-15.5)<6.4)&(Y>oy+21)&(Y<oy+34));img[m]=c[6]
    px(ox+12,oy+12,ox+20,oy+14,c[3])
    # front meadow
    y0=137+4*np.sin(X/36+.4)-3*np.cos(X/70)
    hill(y0,P('2F7B49 3E8F49 55A54A 74BC4E 97D158','14304A 193B50 214A56 2C5B5B 3B6F60'),7,(17,4),.35)
    # sunlit patch and shadow below the dog
    m=((X-187)/34)**2+((Y-166)/5)**2+(vnoise(4,2,8)-.5)*.6<1;img[m]=P('2B6B45','11283F')[0]
    # tufts and flowers
    pal=P('B5E265 256B45 97D158','4E8468 10283F 3B6F60')
    for _ in range(210):
        x,y=r.integers(2,W-3),r.integers(142,H-3)
        
        if x<140 and y>163: continue
        c0=pal[r.integers(0,3)];img[y,x]=c0;img[y-1,x]=c0;img[y,x+1]=c0
        if r.random()<.5: img[y-1,x+2]=c0
    fc=P('FFFFFF FFD23F FF7A59 F7A8D8 FFF3B0','C9C3EA E0B45E B8607A A97BB8 D9C79A')
    for _ in range(58):
        x=r.integers(3,W-4);y=r.integers(144,H-4)
        if (abs(x-187)<32 and y>158) or (x<140 and y>160): continue
        f=fc[[0,0,2,3,1][r.integers(0,5)]]
        for a,b in((0,-1),(0,1),(1,0),(-1,0)): img[y+b,x+a]=f
        img[y,x]=fc[1] if f[2]!=fc[1][2] else fc[2]
    # Goldie, reduced to the same pixels and a small palette
    d=Image.open(root/'Resources/dog/happy.png').convert('RGBA');d=d.crop(d.getchannel('A').point(lambda v:255*(v>40)).getbbox())
    h=112;w=round(d.width*h/d.height);a=np.asarray(d,float)/255
    pm=Image.fromarray((np.dstack([a[...,:3]*a[...,3:],a[...,3:]])*255).astype('uint8'),'RGBA').resize((w,h),Image.BOX)
    q=np.asarray(pm,float);al=q[...,3];rgb=np.clip(q[...,:3]/np.maximum(al,1)[...,None]*255,0,255)
    rgb=np.clip((rgb-128)*1.12+134,0,255)
    m=al>120
    im=Image.fromarray(np.where(m[...,None],rgb,[180,110,50]).astype('uint8')).quantize(22,dither=0).convert('RGB');rgb=np.asarray(im,float)
    if night: rgb=rgb*[.80,.74,.78]+[2,4,20]
    x0,yb=160,H-7;s=img[yb-h:yb,x0:x0+w];s[m]=rgb[m]
    # ball
    bx,by=143,163
    m=(X-bx)**2+(Y-by)**2<27;img[m]=P('C8E23A','8FA05A')[0]
    m2=m&((X-bx+1.5)**2+(Y-by+1.8)**2<9);img[m2]=P('E4F56B','AABB6E')[0]
    m3=m&(abs(np.hypot(X-bx-6,Y-by-1)-4.4)<.6);img[m3]=P('FFFFFF','D5D0E0')[0]
    return Image.fromarray(img.astype('uint8'))
for n,name in enumerate(('day','night')): make(n).save(root/f'Resources/look/meadow-{name}.png',optimize=True)
