# DragonFM icon v3: layered cartoon drawing, every part has its own outline.
VGA = [(0,0,0),(128,0,0),(0,128,0),(128,128,0),(0,0,128),(128,0,128),(0,128,128),(192,192,192),
       (128,128,128),(255,0,0),(0,255,0),(255,255,0),(0,0,255),(255,0,255),(0,255,255),(255,255,255)]
K,R,G,O,N,P,T,S,D,r,g,y,b,m,c,w = range(16)
W=H=32
px=[[None]*W for _ in range(H)]

class Layer:
    def __init__(s): s.c={}
    def ellipse(s,cx,cy,rx,ry,col):
        for yy in range(H):
            for xx in range(W):
                if ((xx+.5-cx)/rx)**2+((yy+.5-cy)/ry)**2<=1: s.c[(xx,yy)]=col
        return s
    def poly(s,pts,col):
        n=len(pts)
        for yy in range(H):
            for xx in range(W):
                X,Y=xx+.5,yy+.5; inside=False
                for i in range(n):
                    x1,y1=pts[i]; x2,y2=pts[(i+1)%n]
                    if (y1>Y)!=(y2>Y) and X<(x2-x1)*(Y-y1)/(y2-y1)+x1: inside=not inside
                if inside: s.c[(xx,yy)]=col
        return s
    def thick(s,pts,rad,col):
        for (x1,y1),(x2,y2) in zip(pts,pts[1:]):
            n=int(max(abs(x2-x1),abs(y2-y1))*4)+1
            for i in range(n+1):
                s.ellipse(x1+(x2-x1)*i/n,y1+(y2-y1)*i/n,rad,rad,col)
        return s
    def recolor(s,pred,col):
        for k in s.c:
            if pred(*k): s.c[k]=col
        return s
    def draw(s,outline=True):
        if outline:
            for (xx,yy) in s.c:
                for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    q=(xx+dx,yy+dy)
                    if q not in s.c and 0<=q[0]<W and 0<=q[1]<H: px[q[1]][q[0]]=K
        for (xx,yy),col in s.c.items(): px[yy][xx]=col

def put(x,y,col):
    if 0<=x<W and 0<=y<H: px[y][x]=col
def line(x1,y1,x2,y2,col):
    n=max(abs(x2-x1),abs(y2-y1),1)
    for i in range(n+1): put(round(x1+(x2-x1)*i/n),round(y1+(y2-y1)*i/n),col)

# ---- back to front ----------------------------------------------------------
# tail, curling up on the left, with a spade tip
Layer().thick([(12,26),(8,28),(4.5,26.5),(3.2,23)],1.5,g).recolor(lambda x,yy: yy>=28 or x<=4,G).draw()
Layer().poly([(3.5,23.5),(0.8,21),(3.4,16.5),(6,21)],G).draw()
# wing, raised behind the back
wing=Layer().poly([(13,14),(8,2.5),(6.5,6.5),(3.5,5.5),(4.5,9.5),(2,10.5),(7,14),(11,16)],G)
wing.draw()
line(12,14,8,4,g); line(11,15,4,7,g); line(10,15,3,11,g)
# back spikes
for (x,yy) in [(11.5,15.5),(10,19),(9.6,22.6)]:
    Layer().poly([(x+1.5,yy-2.2),(x-2.6,yy),(x+1.5,yy+1.6)],y).draw()
# body with soft shading at the bottom-left
body=Layer().ellipse(16.5,21.5,6.3,6.3,g)
body.recolor(lambda x,yy: (x-16.5)*0.7-(yy-21.5)*0.7 < -6.0*0.62 and ((x+.5-16.5)**2+(yy+.5-21.5)**2) > 4.6**2, G)
body.draw()
# belly
Layer().ellipse(18.8,22.6,3.4,4.4,y).recolor(lambda x,yy: yy in (21,24),O).draw(outline=False)
# arm
Layer().ellipse(23.4,20.3,1.5,2.1,g).draw()
# feet with white claws
for fx in (13.3,21.3):
    f=Layer().ellipse(fx,28.2,3,1.8,g); f.draw()
    put(int(fx)-1,29,w); put(int(fx)+1,29,w)
# horns
Layer().poly([(15.5,6),(12.8,0.4),(17.6,4.6)],y).draw()
Layer().poly([(19.6,4.8),(20.6,0.2),(22.6,5.4)],y).draw()
# head + snout (one layer so they share an outline)
head=Layer().ellipse(19,10,6.8,5.9,g).ellipse(25.6,12.1,4.9,3.5,g)
head.draw()
# face
Layer().ellipse(20.8,8.6,2.1,2.7,K).draw(outline=False)
put(20,7,w); put(21,7,w); put(20,8,w); put(22,10,w)       # eye shine
put(28,11,K)                                              # nostril
line(25,14,28,14,K); put(24,13,K)                         # smile
put(22,13,m); put(23,13,m)                                # rosy cheek

def pixels(): return px

if False:
    from PIL import Image
    for scale,name in ((12,"v3_big.png"),(2,"v3_2x.png")):
        im=Image.new("RGB",(W*scale,H*scale),(0,128,128))
        for yy in range(H):
            for xx in range(W):
                if px[yy][xx] is not None:
                    im.paste(VGA[px[yy][xx]],(xx*scale,yy*scale,xx*scale+scale,yy*scale+scale))
        im.save(name)
