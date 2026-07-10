"""Render Material local_fire_department icon via PIL bezier approximation."""
from PIL import Image, ImageDraw

def cubic(p0, p1, p2, p3, t):
    return (
        (1-t)**3*p0[0]+3*(1-t)**2*t*p1[0]+3*(1-t)*t**2*p2[0]+t**3*p3[0],
        (1-t)**3*p0[1]+3*(1-t)**2*t*p1[1]+3*(1-t)*t**2*p2[1]+t**3*p3[1],
    )

def quadratic(p0, p1, p2, t):
    return (
        (1-t)**2*p0[0]+2*(1-t)*t*p1[0]+t**2*p2[0],
        (1-t)**2*p0[1]+2*(1-t)*t*p1[1]+t**2*p2[1],
    )

STEPS = 200

def render_at(size, bg, fill):
    S = size
    img = Image.new("RGBA", (S, S), bg)
    draw = ImageDraw.Draw(img)

    # Scale factor: viewport is 24x24
    sc = S / 24.0

    def p(*args):
        return tuple(v * sc for v in args)

    # ── Outer flame outline ──────────────────────────────────
    # M19.48 12.35
    # c-1.57-4.08-7.16-4.3-5.81-10.23
    # .1-.44-.37-.78-.75-.55
    # C9.29 3.71 6.68 8 8.87 13.62
    # c.18.46-.37.89-.75.59
    # -1.81-1.37-2-3.34-1.84-4.75
    # .06-.52-.62-.77-.91-.34
    # C4.69 10.16 4 11.84 4 14
    # c0 4.22 3.8 7.99 8 8
    # 4.2.01 8-3.77 8-8
    # 0-1.25-.26-2.65-.52-1.65 Z
    pts = []
    def add_cubic(p0, p1, p2, p3):
        for i in range(STEPS):
            pts.append(cubic(p0, p1, p2, p3, i / STEPS))

    x0,y0 = 19.48, 12.35
    # seg1: c -1.57,-4.08 -7.16,-4.3 -5.81,-10.23
    x1,y1 = x0-5.81, y0-10.23
    add_cubic(p(x0,y0), p(x0-1.57,y0-4.08), p(x0-7.16,y0-4.3), p(x1,y1))
    # seg2: c .1,-.44 -.37,-.78 -.75,-.55
    x2,y2 = x1-0.75, y1-0.55
    add_cubic(p(x1,y1), p(x1+0.1,y1-0.44), p(x1-0.37,y1-0.78), p(x2,y2))
    # seg3: C9.29,3.71 6.68,8 8.87,13.62
    x3,y3 = 8.87, 13.62
    add_cubic(p(x2,y2), p(9.29,3.71), p(6.68,8), p(x3,y3))
    # seg4: c .18,.46 -.37,.89 -.75,.59
    x4,y4 = x3-0.75, y3+0.59
    add_cubic(p(x3,y3), p(x3+0.18,y3+0.46), p(x3-0.37,y3+0.89), p(x4,y4))
    # seg5: c -1.81,-1.37 -2,-3.34 -1.84,-4.75
    x5,y5 = x4-1.84, y4-4.75
    add_cubic(p(x4,y4), p(x4-1.81,y4-1.37), p(x4-2,y4-3.34), p(x5,y5))
    # seg6: c .06,-.52 -.62,-.77 -.91,-.34
    x6,y6 = x5-0.91, y5-0.34
    add_cubic(p(x5,y5), p(x5+0.06,y5-0.52), p(x5-0.62,y5-0.77), p(x6,y6))
    # seg7: C4.69,10.16 4,11.84 4,14
    x7,y7 = 4.0, 14.0
    add_cubic(p(x6,y6), p(4.69,10.16), p(4,11.84), p(x7,y7))
    # seg8: c 0,4.22 3.8,7.99 8,8
    x8,y8 = x7+8, y7+8   # = 12, 22
    add_cubic(p(x7,y7), p(x7,y7+4.22), p(x7+3.8,y7+7.99), p(x8,y8))
    # seg9: c 4.2,.01 8,-3.77 8,-8
    x9,y9 = x8+8, y8-8   # = 20, 14
    add_cubic(p(x8,y8), p(x8+4.2,y8+0.01), p(x8+8,y8-3.77), p(x9,y9))
    # seg10: c 0,-1.25 -.26,-2.65 -.52,-1.65  → back to start
    x10,y10 = x9-0.52, y9-1.65  # ≈ 19.48, 12.35
    add_cubic(p(x9,y9), p(x9,y9-1.25), p(x9-0.26,y9-2.65), p(x10,y10))

    draw.polygon(pts, fill=fill)

    # ── Inner highlight ──────────────────────────────────────
    # m-7,7.65 from (19.48,12.35) → (12.48, 20)
    pts2 = []
    ix0,iy0 = 12.48, 20.0
    # c -1.65,0 -3,-1.35 -3,-3
    ix1,iy1 = ix0-3, iy0-3   # 9.48,17
    pts2 += [cubic(p(ix0,iy0), p(ix0-1.65,iy0), p(ix0-3,iy0-1.35), p(ix1,iy1), i/STEPS) for i in range(STEPS)]
    # c 0,-1.49 1.01,-2.62 2.07,-3.55
    ix2,iy2 = ix1+2.07, iy1-3.55   # 11.55, 13.45
    pts2 += [cubic(p(ix1,iy1), p(ix1,iy1-1.49), p(ix1+1.01,iy1-2.62), p(ix2,iy2), i/STEPS) for i in range(STEPS)]
    # c .35,-.31 .89,-.03 .89,.43
    ix3,iy3 = ix2+0.89, iy2+0.43   # 12.44, 13.88
    pts2 += [cubic(p(ix2,iy2), p(ix2+0.35,iy2-0.31), p(ix2+0.89,iy2-0.03), p(ix3,iy3), i/STEPS) for i in range(STEPS)]
    # v .22
    ix4,iy4 = ix3, iy3+0.22   # 12.44, 14.10
    pts2 += [p(ix4,iy4)]
    # c 0,1.15 .86,2.11 2.01,2.14
    ix5,iy5 = ix4+2.01, iy4+2.14   # 14.45, 16.24
    pts2 += [cubic(p(ix4,iy4), p(ix4,iy4+1.15), p(ix4+0.86,iy4+2.11), p(ix5,iy5), i/STEPS) for i in range(STEPS)]
    # c .63,.02 1.03,-.62 .71,-1.14
    ix6,iy6 = ix5+0.71, iy5-1.14   # 15.16, 15.10
    pts2 += [cubic(p(ix5,iy5), p(ix5+0.63,iy5+0.02), p(ix5+1.03,iy5-0.62), p(ix6,iy6), i/STEPS) for i in range(STEPS)]
    # c -.86,-1.39 -.35,-3.06 .5,-4.1
    ix7,iy7 = ix6+0.5, iy6-4.1   # 15.66, 11.0
    pts2 += [cubic(p(ix6,iy6), p(ix6-0.86,iy6-1.39), p(ix6-0.35,iy6-3.06), p(ix7,iy7), i/STEPS) for i in range(STEPS)]
    # c .26,-.32 .72,-.14 .74,.27
    ix8,iy8 = ix7+0.74, iy7+0.27   # 16.4, 11.27
    pts2 += [cubic(p(ix7,iy7), p(ix7+0.26,iy7-0.32), p(ix7+0.72,iy7-0.14), p(ix8,iy8), i/STEPS) for i in range(STEPS)]
    # c .07,1.2 .48,2.71 1.1,3.73
    ix9,iy9 = ix8+1.1, iy8+3.73   # 17.5, 15.0
    pts2 += [cubic(p(ix8,iy8), p(ix8+0.07,iy8+1.2), p(ix8+0.48,iy8+2.71), p(ix9,iy9), i/STEPS) for i in range(STEPS)]
    # C15.91,16.22 15.5,17.5 15.5,18
    ix10,iy10 = 15.5, 18.0
    pts2 += [cubic(p(ix9,iy9), p(15.91,16.22), p(15.5,17.5), p(ix10,iy10), i/STEPS) for i in range(STEPS)]
    # c 0,1.1 -.9,2 -2,2
    ix11,iy11 = ix10-2, iy10+2   # 13.5, 20
    pts2 += [cubic(p(ix10,iy10), p(ix10,iy10+1.1), p(ix10-0.9,iy10+2), p(ix11,iy11), i/STEPS) for i in range(STEPS)]
    # H11.48 → (11.48, 20)
    pts2 += [p(11.48, 20.0)]
    # z (closes to ix0,iy0 = 12.48,20)

    draw.polygon(pts2, fill=(*fill[:3], 160))
    return img

# Dark bg (notification shade)
dark  = render_at(256, (25,25,35,255),   (255,255,255,255))
# Orange preview (colour tint applied by launcher)
orang = render_at(256, (240,240,240,255),(220,75,15,255))
# Small size (16dp ≈ how it actually appears)
small_d = render_at(48, (25,25,35,255), (255,255,255,255))
small_o = render_at(48, (240,240,240,255),(220,75,15,255))

out = Image.new("RGBA", (256*2+30+48*2+20, 256), (90,90,90,255))
out.paste(dark,  (0, 0))
out.paste(orang, (256+10, 0))
y48 = (256-48)//2
out.paste(small_d, (256*2+20, y48))
out.paste(small_o, (256*2+20+48+5, y48))
out.save(r"D:/flutter_proj/JOKER_Joker_Hat/tool/preview/ic_notif_material.png")
print("ok")
