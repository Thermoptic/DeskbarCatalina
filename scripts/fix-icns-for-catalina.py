"""Rebuild an .icns so the 16/32 px sizes use the legacy is32/s8mk + il32/l8mk
(RLE RGB + 8-bit mask) instead of icp4/icp5 PNG, which macOS 10.15 and older
can render as noise in small views (Finder list view)."""
import io, struct, sys
from PIL import Image

def chunks(data):
    i = 8
    while i < len(data):
        t = data[i:i+4]; n = struct.unpack('>I', data[i+4:i+8])[0]
        yield t, data[i+8:i+n]; i += n

def packbits_icns(channel: bytes) -> bytes:
    out = bytearray(); i = 0; n = len(channel)
    while i < n:
        # run of identical bytes (>=3)
        run = 1
        while i + run < n and run < 130 and channel[i+run] == channel[i]:
            run += 1
        if run >= 3:
            out.append(0x80 + run - 3); out.append(channel[i]); i += run; continue
        # literal block up to 128 bytes, stop before a run of 3
        start = i; lit = 0
        while i < n and lit < 128:
            if i + 2 < n and channel[i] == channel[i+1] == channel[i+2]:
                break
            i += 1; lit += 1
        out.append(lit - 1); out += channel[start:start+lit]
    return bytes(out)

def legacy(img: Image.Image, size: int):
    im = img.convert('RGBA').resize((size, size), Image.LANCZOS)
    r, g, b, a = im.split()
    rgb = b''.join(packbits_icns(c.tobytes()) for c in (r, g, b))
    return rgb, a.tobytes()

src, dst = sys.argv[1], sys.argv[2]
data = open(src, 'rb').read()
parts = [(t, b) for t, b in chunks(data) if t not in (b'icp4', b'icp5', b'TOC ', b'is32', b's8mk', b'il32', b'l8mk')]
# best source image: the largest PNG
largest = max((b for t, b in parts if b[:4] == b'\x89PNG'), key=len)
master = Image.open(io.BytesIO(largest))
is32, s8mk = legacy(master, 16)
il32, l8mk = legacy(master, 32)
new = [(b'is32', is32), (b's8mk', s8mk), (b'il32', il32), (b'l8mk', l8mk)] + parts
body = b''.join(t + struct.pack('>I', len(b) + 8) + b for t, b in new)
open(dst, 'wb').write(b'icns' + struct.pack('>I', len(body) + 8) + body)
print('wrote', dst, [t.decode() for t, _ in new])
