#!/usr/bin/env python3
"""Draws the app icon (Aqua button with a Porcelain taskbar) and writes Resources/AppIcon.icns.

Needs cairocffi, numpy and Pillow. Run from the repository root: python3 tools/gen_app_icon.py
"""
import io, math, struct
import cairocffi as cairo, numpy as np
from PIL import Image, ImageFilter
S=1024
def surf(w=S,h=S):
    s=cairo.ImageSurface(cairo.FORMAT_ARGB32,w,h); return s,cairo.Context(s)
def pil(s):
    s.flush()
    a=np.frombuffer(bytes(s.get_data()),np.uint8).reshape(s.get_height(),s.get_width(),4)
    return Image.frombuffer('RGBa',(s.get_width(),s.get_height()),a[...,[2,1,0,3]].tobytes(),'raw','RGBa',0,1).convert('RGBA')
def rgb(h,a=1.0): return ((h>>16)/255,((h>>8)&255)/255,(h&255)/255,a)
def rr(c,x,y,w,h,r):
    r=min(r,w/2,h/2)
    c.new_sub_path()
    c.arc(x+w-r,y+r,r,-math.pi/2,0); c.arc(x+w-r,y+h-r,r,0,math.pi/2)
    c.arc(x+r,y+h-r,r,math.pi/2,math.pi); c.arc(x+r,y+r,r,math.pi,1.5*math.pi); c.close_path()
def lg(x0,y0,x1,y1,*st):
    g=cairo.LinearGradient(x0,y0,x1,y1)
    for o,col in st: g.add_color_stop_rgba(o,*col)
    return g
def rg(x0,y0,r0,x1,y1,r1,*st):
    g=cairo.RadialGradient(x0,y0,r0,x1,y1,r1)
    for o,col in st: g.add_color_stop_rgba(o,*col)
    return g
def fill(c,src):
    if isinstance(src,tuple): c.set_source_rgba(*src)
    else: c.set_source(src)
    c.fill()
def shadow(img,dy=18,blur=22,alpha=.45):
    a=img.getchannel('A').point(lambda v:int(v*alpha))
    sh=Image.new('L',img.size,0); sh.paste(a,(0,dy)); sh=sh.filter(ImageFilter.GaussianBlur(blur))
    out=Image.new('RGBA',img.size,(0,0,0,0)); out.putalpha(sh); out.alpha_composite(img); return out

def orb(c,cx,cy,r,dark=0x0A3F8C,mid=0x2A86E8,light=0x8FE2FF,glyph=True):
    c.arc(cx,cy,r,0,7); fill(c,rg(cx,cy+r*.7,r*.05,cx,cy,r*1.05,(0,rgb(light)),(.55,rgb(mid)),(1,rgb(dark))))
    if glyph:
        g=r*.44; gp=r*.09
        for dx in (-g-gp/2,gp/2):
            for dy in (-g-gp/2,gp/2):
                rr(c,cx+dx,cy+dy+r*.03,g,g,g*.18); fill(c,(0,0.1,0.3,.35))
                rr(c,cx+dx,cy+dy,g,g,g*.18); fill(c,lg(0,cy+dy,0,cy+dy+g,(0,(1,1,1,1)),(1,(.86,.93,1,1))))
    c.save(); c.translate(cx,cy-r*.45); c.scale(1,.62); c.arc(0,0,r*.74,0,7); c.restore()
    fill(c,lg(0,cy-r*.92,0,cy,(0,(1,1,1,.85)),(1,(1,1,1,.04))))
    c.arc(cx,cy,r-1.5,0,7); c.set_source_rgba(0,0.1,0.25,.55); c.set_line_width(max(2,r*.025)); c.stroke()

# ---------------- D: round aqua emblem with a porcelain bar ----------------
def icon_d():
    s,c=surf()
    c.arc(512,490,430,0,7); fill(c,lg(0,60,0,920,(0,rgb(0xFDFEFF)),(.5,rgb(0x9EA6AE)),(.75,rgb(0xE8ECEF)),(1,rgb(0x6D757D))))
    c.arc(512,490,392,0,7); fill(c,lg(0,98,0,882,(0,rgb(0x5A636C)),(1,rgb(0xF2F5F7))))
    orb(c,512,490,378,glyph=False)
    g=150
    for dx in (-g-14,14):
        for dy in (-g-14,14):
            x,y=512+dx,400+dy
            rr(c,x,y+10,g,g,26); fill(c,(0,.08,.25,.35))
            rr(c,x,y,g,g,26); fill(c,lg(0,y,0,y+g,(0,(1,1,1,1)),(1,(.82,.91,1,1))))
    bar=pil(s)
    s,c=surf()
    rr(c,58,640,908,210,62); fill(c,lg(0,640,0,850,(0,rgb(0xFFFFFF)),(.12,rgb(0xF4F2ED)),(.85,rgb(0xD9D5CB)),(1,rgb(0xB9B4A8))))
    rr(c,59,641,906,208,61); c.set_source_rgba(.2,.18,.14,.45); c.set_line_width(3); c.stroke()
    x=96
    for i,col in enumerate([0xF4F2ED,0x35B8B0,0xF4F2ED,0xF4F2ED]):
        w=[132,230,230,132][i]
        rr(c,x,679,w+2,136,34); fill(c,(.3,.27,.2,.28))
        rr(c,x,674,w,134,34); fill(c,lg(0,674,0,808,(0,rgb(0x8FE6DF if i==1 else 0xFFFFFF)),(.5,rgb(col)),(1,rgb(0x2A9B95 if i==1 else 0xE4E0D7))))
        if i==0: orb(c,x+w/2,741,44)
        elif i==3:
            cx,cy=x+w/2,741
            c.arc(cx,cy,42,0,7); fill(c,rgb(0xFFFFFF)); c.arc(cx,cy,42,0,7); c.set_source_rgba(.29,.26,.21,1); c.set_line_width(7); c.stroke()
            c.set_line_cap(cairo.LINE_CAP_ROUND); c.move_to(cx,cy-25); c.line_to(cx,cy); c.line_to(cx+19,cy+9); c.stroke()
        else:
            rr(c,x+28,712,58,58,14); fill(c,rgb(0x2D8CF0 if i==1 else 0xF39C34)); rr(c,x+28,712,58,26,12); fill(c,(1,1,1,.4))
            rr(c,x+104,733,96,17,8); fill(c,(.02,.16,.17,.65) if i==1 else (.29,.26,.21,.6))
        x+=w+17
    bar.alpha_composite(shadow(pil(s),18,18,.5))
    return shadow(bar,18,22,.4)


# 16 and 32 pt: the same button and bar with fewer, larger parts, so they stay readable.
def icon_small():
    s, c = surf()
    c.arc(512,480,470,0,7); fill(c,lg(0,10,0,950,(0,rgb(0xEEF1F4)),(1,rgb(0x6D757D))))
    orb(c,512,480,420,glyph=False)
    g=184
    for dx in (-g-22,22):
        for dy in (-g-22,22):
            rr(c,512+dx,360+dy,g,g,30); fill(c,(1,1,1,1))
    rr(c,20,610,984,310,100); fill(c,lg(0,610,0,920,(0,rgb(0xFFFFFF)),(1,rgb(0xD3CEC2))))
    rr(c,22,612,980,306,98); c.set_source_rgba(.2,.18,.14,.7); c.set_line_width(22); c.stroke()
    for x,w,col in [(88,210,0x2A86E8),(340,380,0x1FA59D),(762,174,0x4A4336)]:
        rr(c,x,684,w,162,48); fill(c,rgb(col))
    return shadow(pil(s),14,16,.4)

def png(image):
    out = io.BytesIO(); image.save(out, "PNG"); return out.getvalue()

def rle(data):
    """The run-length coding of the old is32/il32 entries."""
    out, i, n = bytearray(), 0, len(data)
    while i < n:
        run = 1
        while i + run < n and run < 130 and data[i + run] == data[i]:
            run += 1
        if run >= 3:
            out += bytes([run + 125, data[i]]); i += run
            continue
        j = i
        while j < n and j - i < 128 and not (j + 2 < n and data[j] == data[j + 1] == data[j + 2]):
            j += 1
        out.append(j - i - 1); out += data[i:j]; i = j
    return bytes(out)

def main():
    big, small = icon_d(), icon_small()
    size = lambda px: (small if px <= 64 else big).resize((px, px), Image.LANCZOS)
    entries = []
    # Catalina draws 16 and 32 px correctly only from these old formats.
    for px, colour, mask in [(16, b"is32", b"s8mk"), (32, b"il32", b"l8mk")]:
        r, g, b, a = size(px).split()
        entries += [(colour, rle(r.tobytes()) + rle(g.tobytes()) + rle(b.tobytes())), (mask, a.tobytes())]
    for kind, px in [(b"ic11", 32), (b"ic12", 64), (b"ic07", 128), (b"ic13", 256), (b"ic08", 256),
                     (b"ic14", 512), (b"ic09", 512), (b"ic10", 1024)]:
        entries.append((kind, png(size(px))))
    body = b"".join(k + struct.pack(">I", len(v) + 8) + v for k, v in entries)
    with open("Resources/AppIcon.icns", "wb") as f:
        f.write(b"icns" + struct.pack(">I", len(body) + 8) + body)

if __name__ == "__main__":
    main()
