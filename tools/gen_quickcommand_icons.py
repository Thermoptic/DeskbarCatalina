"""Quick Command icon set: edit ICONS, run `python3 tools/gen_quickcommand_icons.py` for a preview
sheet (needs Pillow) or with --swift to print the table for QuickCommandIcons.swift."""
import math, sys
from PIL import Image, ImageDraw

def star(cx, cy, ro, ri, n=5):
    pts=[]
    for i in range(n*2):
        r = ro if i%2==0 else ri
        a = math.pi/2 + i*math.pi/n
        pts += [cx+r*math.cos(a), cy+r*math.sin(a)]
    return pts

def heart():
    pts=[]
    for i in range(0,64):
        t = 2*math.pi*i/64
        x = 16*math.sin(t)**3
        y = 13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t)
        pts += [8 + x*0.37, 8.3 + y*0.37]
    return pts

def gear():
    pts=[]
    n=8
    for i in range(n):
        a0 = 2*math.pi*i/n
        for da, r in [(-0.20,5.0),(-0.12,6.7),(0.12,6.7),(0.20,5.0)]:
            a = a0+da
            pts += [8+r*math.cos(a), 8+r*math.sin(a)]
    return pts

def hexagon(r=6.6):
    pts=[]
    for i in range(6):
        a = math.pi/2 + i*math.pi/3
        pts += [8+r*math.cos(a), 8+r*math.sin(a)]
    return pts

def moon():
    # outer circle O, inner (cutting) circle I
    ox,oy,orr = 7.6,8.0,6.3
    ix,iy,irr = 10.6,9.8,5.2
    d = math.hypot(ix-ox, iy-oy)
    a = (orr**2 - irr**2 + d**2)/(2*d)
    h = math.sqrt(orr**2 - a**2)
    ux,uy = (ix-ox)/d,(iy-oy)/d
    px,py = ox+a*ux, oy+a*uy
    p1 = (px+h*(-uy), py+h*ux)
    p2 = (px-h*(-uy), py-h*ux)
    th1 = math.atan2(p1[1]-oy,p1[0]-ox); th2 = math.atan2(p2[1]-oy,p2[0]-ox)
    # arc on O going the long way, away from I
    away = math.atan2(oy-iy, ox-ix)
    def norm(x): return (x+math.pi)%(2*math.pi)-math.pi
    # choose direction from th1 to th2 that passes through 'away'
    def passes(start,end,mid,ccw):
        if ccw:
            s,e,m = 0,(end-start)%(2*math.pi),(mid-start)%(2*math.pi)
        else:
            s,e,m = 0,(start-end)%(2*math.pi),(start-mid)%(2*math.pi)
        return m<=e
    ccw = passes(th1,th2,away,True)
    pts=[]
    N=40
    span = (th2-th1)%(2*math.pi) if ccw else -((th1-th2)%(2*math.pi))
    for i in range(N+1):
        t = th1+span*i/N
        pts += [ox+orr*math.cos(t), oy+orr*math.sin(t)]
    # inner arc back from p2 to p1 along I, the part inside O (towards O center)
    j1 = math.atan2(p1[1]-iy,p1[0]-ix); j2 = math.atan2(p2[1]-iy,p2[0]-ix)
    toward = math.atan2(oy-iy, ox-ix)
    def pass2(start,end,mid,ccw):
        if ccw:
            e,m = (end-start)%(2*math.pi),(mid-start)%(2*math.pi)
        else:
            e,m = (start-end)%(2*math.pi),(start-mid)%(2*math.pi)
        return m<=e
    ccw2 = pass2(j2,j1,toward,True)
    span2 = (j1-j2)%(2*math.pi) if ccw2 else -((j2-j1)%(2*math.pi))
    for i in range(1,N):
        t = j2+span2*i/N
        pts += [ix+irr*math.cos(t), iy+irr*math.sin(t)]
    return pts

def refresh():
    # arc 60..330 deg ccw, arrow head at 330 pointing along ccw tangent
    cx,cy,r = 8,8,5.4
    a1 = math.radians(330)
    px,py = cx+r*math.cos(a1), cy+r*math.sin(a1)
    tx,ty = -math.sin(a1), math.cos(a1)   # ccw tangent
    nx,ny = math.cos(a1), math.sin(a1)
    tip = (px+tx*2.6, py+ty*2.6)
    b1 = (px+nx*2.4, py+ny*2.4)
    b2 = (px-nx*2.4, py-ny*2.4)
    return "A 8 8 5.4 60 330 w1.5; P f c %.2f %.2f %.2f %.2f %.2f %.2f" % (tip+b1+b2)

def fmt(pts): return " ".join("%.2f"%p for p in pts)

ICONS = [
 ("bolt","Lightning","P f c 9.5 14.5 3.5 8 7.5 8 6.5 1.5 12.5 8.5 8.5 8.5"),
 ("terminal","Terminal","R 1.5 2.5 13 11 2; P 4 10 7 8 4 6; L 8.5 5.8 11.5 5.8"),
 ("globe","Globe","C 8 8 6.2; L 1.8 8 14.2 8; E 8 8 2.8 6.2"),
 ("folder","Folder","P c 1.5 3 1.5 12.5 6 12.5 7.5 11 14.5 11 14.5 3"),
 ("document","Document","P c 3.5 1.5 3.5 14.5 9.5 14.5 12.5 11.5 12.5 1.5; P 9.5 14.5 9.5 11.5 12.5 11.5; L 5.5 8 10.5 8; L 5.5 5.5 10.5 5.5"),
 ("star","Star","P c f "+fmt(star(8,8.4,6.6,2.8))),
 ("heart","Heart","P c f "+fmt(heart())),
 ("trash","Trash","L 2.5 12.5 13.5 12.5; P 6 12.5 6 14 10 14 10 12.5; P 4 12.5 4.8 2 11.2 2 12 12.5; L 6.5 5 6.5 10; L 9.5 5 9.5 10"),
 ("refresh","Refresh",refresh()),
 ("power","Power","A 8 8 5.6 120 420 w1.5; L 8 8.5 8 14.5 w1.6"),
 ("lock","Lock","R 3 1.5 10 7.5 1.5; A 8 9 3 0 180; C 8 5.3 1 f"),
 ("moon","Moon","P c f "+fmt(moon())),
 ("sun","Sun","C 8 8 3; "+"; ".join("L %.2f %.2f %.2f %.2f"%(8+4.9*math.cos(a),8+4.9*math.sin(a),8+7*math.cos(a),8+7*math.sin(a)) for a in [i*math.pi/4 for i in range(8)])),
 ("cloud","Cloud","C 5 7 3 f; C 9.2 8.6 3.8 f; C 12 6.3 2.6 f; R 3.5 3.5 10 5.3 2.6 f"),
 ("music","Music","C 4.5 3.5 2 f; C 11 2.5 2 f; L 6.5 3.5 6.5 12.5; L 13 2.5 13 11.5; P f c 6.5 12.5 13 11.2 13 14 6.5 15.3"),
 ("gear","Settings","P c "+fmt(gear())+"; C 8 8 2.2"),
 ("bell","Bell","A 8 9 4.5 0 180; L 3.5 9 2.5 4; L 12.5 9 13.5 4; L 2.5 4 13.5 4; C 8 2 1.1 f; L 8 13.5 8 14.8"),
 ("bookmark","Bookmark","P c 4 1.5 4 14.5 12 14.5 12 1.5 8 5.2"),
 ("home","Home","P 1.5 7.5 8 14 14.5 7.5; P 3.5 8.8 3.5 1.5 12.5 1.5 12.5 8.8; P 6.5 1.5 6.5 5.5 9.5 5.5 9.5 1.5"),
 ("mail","Mail","R 1.5 3 13 10 1.5; P 1.8 12.3 8 7 14.2 12.3"),
 ("search","Search","C 7 7 4.6; L 10.3 10.3 14 14 w2"),
 ("code","Code","P 5.5 11 2 8 5.5 5; P 10.5 11 14 8 10.5 5; L 9 13 7 3"),
 ("rocket","Rocket","P c 8 15 5.5 10 5.5 4.5 10.5 4.5 10.5 10; C 8 9 1.1 f; P 5.5 7.5 3.5 3.5 5.5 4.5; P 10.5 7.5 12.5 3.5 10.5 4.5; P 7 4.5 8 1.5 9 4.5"),
 ("flag","Flag","L 3.5 1.5 3.5 14.5; P c f 3.5 14 13 11.2 3.5 8.4"),
 ("key","Key","C 4.8 8 3.2; L 8 8 14 8; L 12 8 12 5.3; L 14 8 14 6"),
 ("wifi","Wi-Fi","A 8 2.5 3.6 48 132; A 8 2.5 6.8 45 135; A 8 2.5 10 43 137; C 8 2.5 1.1 f"),
 ("download","Download","L 8 14 8 5.5; P 4.5 8.5 8 5.2 11.5 8.5; L 2.5 2.5 13.5 2.5"),
 ("upload","Upload","L 8 5 8 13.5; P 4.5 10.5 8 14 11.5 10.5; L 2.5 2.5 13.5 2.5"),
 ("clipboard","Clipboard","R 3 1.5 10 12 1.5; R 5.5 12 5 2.8 1; L 5.5 8 10.5 8; L 5.5 5.5 9.5 5.5"),
 ("play","Play","P c f 4.8 2.5 4.8 13.5 13 8"),
 ("bug","Bug","E 8 7.2 3 4.3; C 8 12.6 1.7; L 5 9 2.5 10.5; L 5 7 2 7; L 5 5 2.5 3.5; L 11 9 13.5 10.5; L 11 7 14 7; L 11 5 13.5 3.5; L 7 14 6 15.2; L 9 14 10 15.2"),
 ("coffee","Coffee","P 2.5 11 3.5 3 10.5 3 11.5 11; L 2.5 11 11.5 11; A 11.3 7.3 2.4 -90 90; L 2 1.6 12.5 1.6; L 5.5 12.8 5.5 14.5; L 8 12.8 8 14.5"),
 ("bulb","Idea","C 8 9 4.6; P 6 4.4 6 2.6 10 2.6 10 4.4; L 6.6 1.4 9.4 1.4; P 6.3 7 8 9 9.7 7"),
 ("plane","Send","P c 1.5 8 14.5 14 11.5 2 7.5 6; L 7.5 6 14.5 14"),
 ("eye","Eye","E 8 8 6.6 4.2; C 8 8 1.9 f"),
 ("tag","Tag","P c 2 14 2 8.6 8 2.6 13.6 8 8.2 14; C 5 11.2 1 f"),
 ("smile","Smile","C 8 8 6.2; C 5.6 9.6 0.8 f; C 10.4 9.6 0.8 f; A 8 8 3.6 205 335"),
 ("hexagon","Hexagon","P c "+fmt(hexagon())+"; C 8 8 1.6 f"),
 ("plus","Plus","L 8 3 8 13 w1.8; L 3 8 13 8 w1.8"),
 ("chat","Chat","P c 2 13.5 14 13.5 14 5.5 7 5.5 4 2.5 4.2 5.5 2 5.5; L 5 10 11 10; L 5 8 9 8"),
 ("calendar","Calendar","R 2 2 12 11.5 1.5; L 2 10 14 10; L 5 12.2 5 14.8; L 11 12.2 11 14.8"),
 ("shield","Shield","P c 8 14.5 2.5 12.5 2.5 7.5 8 1.5 13.5 7.5 13.5 12.5; P 5.5 8 7.4 6 10.6 9.6"),
 ("drive","Drive","R 1.5 4 13 8 2; C 11.5 8 1 f; L 4 8 8 8"),
 ("pin","Pin","C 8 9.6 3.4; P 4.8 7.8 8 1.5 11.2 7.8; C 8 9.6 1.1 f"),
]

def parse(spec):
    shapes=[]
    for part in spec.split(";"):
        t = part.split()
        if not t: continue
        op=t[0]; nums=[]; fill=False; closed=False; w=1.4
        for tok in t[1:]:
            if tok=="f": fill=True
            elif tok=="c": closed=True
            elif tok.startswith("w") and len(tok)>1: w=float(tok[1:])
            else: nums.append(float(tok))
        shapes.append((op,nums,fill,closed,w))
    return shapes

def sample(op,n,closed):
    pts=[]
    if op=="L": pts=[(n[0],n[1]),(n[2],n[3])]
    elif op=="P":
        pts=[(n[i],n[i+1]) for i in range(0,len(n),2)]
    elif op=="C":
        cx,cy,r=n[0],n[1],n[2]; pts=[(cx+r*math.cos(2*math.pi*i/48),cy+r*math.sin(2*math.pi*i/48)) for i in range(49)]
    elif op=="E":
        cx,cy,rx,ry=n[:4]; pts=[(cx+rx*math.cos(2*math.pi*i/48),cy+ry*math.sin(2*math.pi*i/48)) for i in range(49)]
    elif op=="R":
        x,y,w,h,r=n[0],n[1],n[2],n[3],(n[4] if len(n)>4 else 0)
        r=min(r,w/2,h/2)
        def arc(cx,cy,a0):
            return [(cx+r*math.cos(math.radians(a0+k*90/8)),cy+r*math.sin(math.radians(a0+k*90/8))) for k in range(9)]
        pts = arc(x+w-r,y+r,-90)+arc(x+w-r,y+h-r,0)+arc(x+r,y+h-r,90)+arc(x+r,y+r,180)
        pts.append(pts[0])
    elif op=="A":
        cx,cy,r,a0,a1=n[:5]
        if a1<a0: a1+=360
        steps=max(8,int((a1-a0)/6))
        pts=[(cx+r*math.cos(math.radians(a0+(a1-a0)*i/steps)),cy+r*math.sin(math.radians(a0+(a1-a0)*i/steps))) for i in range(steps+1)]
    return pts

def render(spec, S, color=(255,255,255,255)):
    img = Image.new("RGBA",(16*S,16*S),(0,0,0,0)); d=ImageDraw.Draw(img)
    def px(p): return (p[0]*S,(16-p[1])*S)
    for op,n,fill,closed,w in parse(spec):
        pts=[px(p) for p in sample(op,n,closed)]
        if fill and len(pts)>2:
            d.polygon(pts,fill=color)
        if not fill or op in ("P","L","A"):
            if not fill:
                if closed and op=="P": pts=pts+[pts[0]]
                d.line(pts,fill=color,width=int(w*S),joint="curve")
                r=w*S/2
                for p in (pts[0],pts[-1]) if op!="C" else []:
                    d.ellipse([p[0]-r,p[1]-r,p[0]+r,p[1]+r],fill=color)
    return img

if __name__=="__main__":
    if "--swift" in sys.argv:
        # Print the table for Sources/DeskBar/Utilities/QuickCommandIcons.swift
        for k,t,spec in ICONS:
            print('        QuickCommandIconDefinition(id: "%s", title: "%s", spec: "%s"),' % (k,t,spec))
        sys.exit(0)
    S=20; cols=8; rows=(len(ICONS)+cols-1)//cols
    sheet=Image.new("RGB",(cols*(16*S+30),rows*(16*S+50)),(40,44,52))
    d=ImageDraw.Draw(sheet)
    for i,(k,t,spec) in enumerate(ICONS):
        im=render(spec,S)
        x=(i%cols)*(16*S+30)+15; y=(i//cols)*(16*S+50)+10
        sheet.paste(im,(x,y),im)
        d.text((x,y+16*S+4),k,fill=(200,200,200))
    sheet.save(__file__.replace("gen_quickcommand_icons.py","icons_preview.png"))
    # small-size check at 16px and 32px
    small=Image.new("RGB",(len(ICONS)*34,40),(40,44,52))
    for i,(k,t,spec) in enumerate(ICONS):
        im=render(spec,2); small.paste(im,(i*34+1,4),im)
    small=small.resize((small.width*2,small.height*2),Image.NEAREST)
    small.save(__file__.replace("gen_quickcommand_icons.py","icons_small.png"))
    print(len(ICONS),"icons")
