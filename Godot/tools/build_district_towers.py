"""Bake the Financial District kit. Pass a staging directory; district_mesh_baker.gd packs its JSON."""
import json
import math
import sys
from pathlib import Path

OUT = Path(sys.argv[1])
OUT.mkdir(parents=True, exist_ok=True)
CREAM, LIMESTONE, GOLD = "f1dec0", "cfbcaa", "c79a65"
COPPER, SILVER, INK = "ae7663", "a6bbc3", "334f63"
AQUA, BLUE, ROSE, TEAL = "57a6ac", "6697b2", "be8991", "328584"
IVORY, LAGOON, PEACH = "ffddac", "8ff5ef", "ff989e"
materials = ("stone", "glass", "metal", "light")
parts = {}
WHITE = "ffffff"


def add(a, b):
    return tuple(x+y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x-y for x, y in zip(a, b))


def mul(a, k):
    return tuple(k*x for x in a)


def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def unit(v):
    return mul(v, 1/math.hypot(*v))


def face(points, mat, color, uv=None):
    """CCW outward input; Godot front faces use clockwise indices."""
    g = parts.setdefault(mat, dict(v=[], n=[], uv=[], c=[], i=[]))
    base = len(g["c"])
    n = unit(cross(sub(points[1], points[0]), sub(points[2], points[0])))
    for i, p in enumerate(points):
        g["v"].extend(round(k, 4) for k in p)
        g["n"].extend(round(k, 5) for k in n)
        g["uv"].extend(round(k, 4) for k in (uv[i] if uv else (p[0], p[2])))
        g["c"].append(color)
    for i in range(1, len(points)-1):
        g["i"].extend((base, base+i+1, base+i))


def footprint(w, d, radius=.1, steps=1):
    r = min(radius, w*.49, d*.49)
    points = []
    for cx, cz, angle in [(w/2-r,d/2-r,90),(w/2-r,-d/2+r,0),
                          (-w/2+r,-d/2+r,-90),(-w/2+r,d/2-r,-180)]:
        for i in range(steps+1):
            t = math.radians(angle-90*i/steps)
            points.append((cx+r*math.cos(t), cz+r*math.sin(t)))
    return points


def volume(x, base, z, w, h, d, mat, color, radius=0, steps=1, top=1., shift=0.):
    outline = footprint(w,d,radius,steps) if radius else [(w/2,d/2),(w/2,-d/2),(-w/2,-d/2),(-w/2,d/2)]
    bottom = [(x+u,base,z+v) for u,v in outline]
    upper = [(x+shift+u*top,base+h,z+v*top) for u,v in outline]
    span = 0.
    for i in range(len(outline)):
        j = (i+1) % len(outline)
        end = span + math.dist(bottom[i], bottom[j])
        face([bottom[i],bottom[j],upper[j],upper[i]],mat,color,[(span,base),(end,base),(end,base+h),(span,base+h)])
        span = end
    face(upper, mat if mat != "glass" else "metal", color if mat != "glass" else SILVER)
    if base > .01:
        face(bottom[::-1], "metal" if mat=="glass" else mat, color)


def beam(a,b,r,color,mat="metal",sides=6):
    axis=unit(sub(b,a))
    side=unit(cross(axis,(0,1,0) if abs(axis[1])<.98 else (1,0,0)))
    up=cross(axis,side)
    rings=[]
    for p in (a,b):
        rings.append([add(p,add(mul(side,r*math.cos(i*math.tau/sides)),mul(up,r*math.sin(i*math.tau/sides)))) for i in range(sides)])
    lo,hi=rings
    for i in range(sides):
        j=(i+1)%sides
        face([lo[i],lo[j],hi[j],hi[i]],mat,color)
    face(hi,mat,color)
    face(lo[::-1],mat,color)


def band(x,y,z,w,d,color=CREAM,r=1,h=.26):
    volume(x,y,z,w,h,d,"stone",color,r,3)


def mast(x,y,z,length):
    beam((x,y,z),(x,y+length,z),.12,SILVER)
    beam((x,y+length-.5,z),(x,y+length+.12,z),.16,"ff745c","light")


# A one-stroke architectural alphabet. Lettering is geometry within the neon batch.
letters = {
"A":["04 20 44","13 33"],"B":["04 00 30 41 32 02","32 43 34 04"],
"C":["40 10 01 03 14 44"],"D":["04 00 20 41 43 24 04"],
"E":["40 00 04 44","02 32"],"F":["40 00 04","02 32"],
"G":["40 10 01 03 14 44 42 22"],"H":["00 04","40 44","02 42"],
"I":["00 40","20 24","04 44"],"L":["00 04 44"],"M":["04 00 22 40 44"],
"N":["04 00 44 40"],"O":["10 30 41 43 34 14 03 01 10"],
"P":["04 00 30 41 32 02"],"R":["04 00 30 41 32 02","22 44"],
"S":["40 10 01 12 32 43 34 04"],"T":["00 40","20 24"],
"U":["00 03 14 34 43 40"],"X":["00 44","40 04"],"Y":["00 22 40","22 24"],
"Z":["00 40 04 44"],"V":["00 24 40"]}


def sign(word,x,y,z,height,color=IVORY):
    step=height*1.04
    for i,ch in enumerate(word):
        for stroke in letters.get(ch,[]):
            pts=[(x+(i-(len(word)-1)/2)*step+(int(p[0])-2)*height*.19,
                  y+(4-int(p[1]))*height*.25,z) for p in stroke.split()]
            for a,b in zip(pts,pts[1:]):
                beam(a,b,height*.036,color,"light",4)


def planter(x,y,z,w):
    volume(x,y,z,w,.53,1.18,"stone",LIMESTONE,.2,2)
    volume(x,y+.48,z,w-.25,.35,.9,"stone","456f62",.3,2,top=.89)
    count=max(3,round(w*1.35))
    for j in range(count):
        u=(j+.5)/count
        center=(x+w*(u-.5)*.89,y+.64,z+.15*math.sin(11*j))
        for k in range(3):
            phi=k*2.1+j*1.2
            dx,dz=math.cos(phi),math.sin(phi)
            mid=add(center,(dx*.18,.28,dz*.18))
            tip=add(center,(dx*.43,.46+.11*math.cos(j),dz*.43))
            left=add(mid,(-dz*.12,0,dx*.12))
            right=add(mid,(dz*.12,0,-dx*.12))
            for corners in [(center,right,tip),(center,tip,left)]:
                face(corners,"stone",("72926a","60967b","90ac7b")[k])


def lobby(w,d,title,accent):
    # Recessed lobby, raised stone base, sheltered doors and an illuminated soffit.
    volume(0,0,0,w+1,.32,d+1,"stone",LIMESTONE,.9,3)
    volume(0,.32,0,w-1.6,4.7,d-1.6,"glass",accent,1.1,3)
    for side in (-1,1):
        for x in (w*.19,w*.42):
            volume(side*x,.32,d*.5-.24,.49,4.72,.7,"metal",GOLD)
        planter(side*w*.35,.32,d*.5+.65,w*.18)
    volume(0,.32,d*.5-.64,4.5,3.55,.2,"metal",GOLD)
    for x in (-1.05,1.05):
        volume(x,.35,d*.5-.48,1.92,3.28,.14,"glass","a2bfbe")
        beam((x-.3,1.2,d*.5-.34),(x-.3,2.4,d*.5-.34),.043,GOLD)
    band(0,4.92,0,w+.35,d+.35,CREAM,.8,.42)
    volume(0,3.7,d*.5+.78,w*.59,.38,3.5,"metal",GOLD,.4,3)
    volume(0,3.70,d*.5+2.55,w*.55,.08,.08,"light",IVORY)
    finishes = {"TIDAL":(TEAL,LAGOON), "MERIDIAN":("865449",IVORY),
                "BISCAYNE":("688c8d",IVORY), "PRISM":("4f607b",LAGOON),
                "AZUL COURT":("496d8a","c5edf5"), "SOLSTICE":("aa7158","ffd2a2")}
    plaque,light=finishes[title]
    width=max(7.5,len(title)*1.12+2.55)
    volume(0,4.12,d*.5+.18,width,1.48,.31,"metal",plaque,.12)
    sign(title,0,4.40,d*.5+.37,.84,light)
    for h in (4.22,5.48):
        beam((-width/2+.24,h,d*.5+.35),(width/2-.24,h,d*.5+.35),.034,GOLD)
    for side in (-1,1):
        for j in range(3):
            x=side*(w*.42+.11*j)
            volume(x,.35,d*.5+.12,.047,4.5,.075,"metal",SILVER)
        # Recessed display cases, kickplates and canopies give the sidewalk scale.
        x=side*w*.31
        volume(x,.37,d*.5-.69,2.4,.33,.2,"metal",GOLD)
        volume(x,2.4,d*.5-.68,1.30,1.65,.18,"metal",plaque)
        for j in range(4):
            volume(x-.07,2.65+j*.25,d*.5-.565,.84 if j==3 else .57,.038,.045,"light",light)
        for j in range(3):
            beam((side*w*.22,4.56,d*.5+.01),(side*w*.22,4.05,d*.5+1.4+j*.30),.045,GOLD)



def plant_room(x,y,z,w,d):
    volume(x,y,z,w,1.9,d,"metal",SILVER,.3)
    for i in range(3):
        volume(x-w*.27+i*w*.27,y+.28,z+d*.5+.02,w*.2,.97,.08,"metal",INK)
        for j in range(3):
            volume(x-w*.27+i*w*.27,y+.35+j*.33,z+d*.5+.09,w*.2,.07,.07,"metal",SILVER)


def tidal():
    lobby(26,20,"TIDAL",AQUA)
    for base,h,w,d in [(5.3,16,25,18),(21.3,47.6,22,16),(68.9,10.2,18.3,14.4)]:
        volume(0,base,0,w,h,d,"glass",AQUA,4.3,5)
        for y in range(1,round(h/3.4)):
            if y%3==0:
                band(0,base+y*3.4,0,w+.33,d+.33,SILVER,4.35,.17)
        band(0,base+h,0,w+.44,d+.44,CREAM,4.4,.34)
    for side in (-1,1):
        for j in range(3):
            x=side*(5.6+j*.76)
            high=84-j*2.7
            volume(x,6,6.8,.25,high-6,1.4,"metal",SILVER)
            beam((x,69,7.53),(x,high,7.53),.07,LAGOON,"light")
    # A horizontal tenant name projects above the podium cornice.
    volume(0,17.4,9.25,10,2.1,.35,"metal",TEAL,.18)
    sign("EXCHANGE",0,17.85,9.48,.99,LAGOON)
    plant_room(0,79.7,0,7,5)
    mast(-2,81.6,0,5)


def meridian():
    lobby(28,21,"MERIDIAN",ROSE)
    for base,h,w,d in [(5.3,14,27.5,20.5),(19.3,31,24,18),(50.3,21,19.5,16),(71.3,10,15.2,13),(81.3,7,11,10),(88.3,5.8,7.3,7)]:
        volume(0,base,0,w,h,d,"glass",ROSE,1.15,2)
        for side in (-1,1):
            for pct in (.22,.40):
                volume(side*w*pct,base,d/2+.18,.62,h,.71,"stone",CREAM)
            volume(side*(w*.5),base,0,.5,h,d*.52,"stone",LIMESTONE)
        band(0,base+h-.48,0,w+.56,d+.56,CREAM,1.15,.52)
    for x,h in [(-2,77),(0,88),(2,77)]:
        volume(x,6.1,9.3,.88,h,.95,"stone",CREAM)
        beam((x,7,9.83),(x,h+5.9,9.83),.065,IVORY,"light")
    volume(0,94.1,0,4.9,4.6,4.8,"metal",GOLD,.4,2,top=.4)
    mast(0,98.7,0,7)
    # Bronze clock on the central stone fin.
    hub=(0,66.3,10.05)
    for j in range(24):
        a,b=j*math.tau/24,(j+1)*math.tau/24
        beam(add(hub,(1.8*math.cos(a),1.8*math.sin(a),0)),
             add(hub,(1.8*math.cos(b),1.8*math.sin(b),0)),.095,GOLD)
    beam(hub,add(hub,(.35,1.19,.07)),.10,IVORY,"light")
    beam(hub,add(hub,(-.89,.37,.09)),.12,IVORY,"light")
    for side in (-1,1):
        for i in range(3):
            volume(side*(7+i*1.5),12,9.6,.33,19-i*2.2,1.1,"metal",GOLD)


def biscayne():
    lobby(29,19,"BISCAYNE",TEAL)
    for x,z,w,d,stories in [(-5.4,0,16.9,16.4,14),(7.7,-.9,10.8,14.1,10)]:
        base=5.34
        volume(x,base,z,w,stories*3.35,d,"glass",TEAL,2.6,5)
        for j in range(1,stories+1):
            y=base+j*3.35
            band(x,y-.27,z+.2,w+2.4,d+2.4,CREAM,3.3,.28)
            # Pale blue parapets with thin continuous brass handrails.
            front=z+d/2+1.31
            volume(x,y,front,w-3,.70,.14,"metal","8daeb5")
            beam((x-w/2+1.45,y+.85,front),(x+w/2-1.45,y+.85,front),.065,GOLD)
            for rail in range(5):
                xpost=x+(rail-2)*(w-3)/4.2
                volume(xpost,y,front+.10,.07,.87,.07,"metal",GOLD)
            if j%3==1:
                planter(x+(-1)**j*w*.23,y,front-.65,3.7)
            if j%4==0:
                beam((x-w*.32,y-.2,front),(x+w*.32,y-.2,front),.055,IVORY,"light")
        top=base+stories*3.35
        plant_room(x,top+.05,z-1.8,w*.42,4.7)
        for side in (-1,1):
            volume(x+side*w*.36,top,z,.24,2.7,.24,"metal",GOLD)
        for j in range(7):
            volume(x-w*.36+j*w*.12,top+2.64,z,.32,.24,5.7,"stone",CREAM)


def prism():
    lobby(24,22,"PRISM",BLUE)
    volume(0,5.34,0,21,70,19,"glass",BLUE,3.1)
    volume(0,75.34,0,21,12,19,"glass",BLUE,3.1,top=.77,shift=1.5)
    for side in (-1,1):
        for level in range(5):
            y=5.4+level*14
            for j in range(2):
                start=-7.65+j*7.65
                for a,b in [(start,start+7.65),(start+7.65,start)]:
                    beam((a,y,side*9.59),(b,y+14,side*9.59),.17,SILVER)
            beam((side*10.56,y,-6.2),(side*10.56,y+14,6.2),.2,GOLD)
            beam((side*10.56,y,6.2),(side*10.56,y+14,-6.2),.2,GOLD)
        beam((side*7.4,75.4,9.6),(1.5+side*5.7,87.34,7.48),.12,LAGOON,"light")
    band(1.5,87.34,0,16.6,15,CREAM,2.5,.38)
    plant_room(1.4,87.72,-1,8,6)
    mast(3,89.62,-1,4.6)


def azul():
    lobby(33,21,"AZUL COURT",BLUE)
    for side,height,tint in [(-1,51.2,AQUA),(1,66.4,BLUE)]:
        x=side*9.2
        volume(x,5.3,0,12.7,height,17.4,"glass",tint,2.2,4)
        for j in range(1,int(height/3.4),2):
            band(x,5.3+j*3.4,0,13.07,17.77,SILVER,2.2,.22)
        for dx in (-3.9,3.9):
            volume(x+dx,5.3,8.85,.35,height+1,.55,"metal",GOLD)
        band(x,5.3+height,0,13.45,18.1,CREAM,2.35,.45)
        plant_room(x,5.75+height,-1,6.2,4.2)
        beam((x-3.8,5.56+height,9.1),(x+3.8,5.56+height,9.1),.093,LAGOON,"light")
    for y in (22.3,42.7):
        volume(0,y,-.4,7.45,3.2,6.3,"glass","7aa9af")
        for h in (0,3.15):
            band(0,y+h,-.4,7.9,6.8,CREAM,.4,.28)
        for i in range(4):
            beam((-3.5+i*1.75,y+.22,2.84),(-1.75+i*1.75,y+3.1,2.84),.091,GOLD)


def solstice():
    lobby(26,21,"SOLSTICE",GOLD)
    outline = footprint(22,17,7.8,7)
    volume(0,5.34,0,22,51,17,"glass","c39784",7.8,7)
    volume(0,56.34,0,22,23.8,17,"glass","bb928e",7.8,7,top=.77,shift=-1.3)
    for j in range(1,15):
        if j%2==0:
            band(0,5.34+j*3.4,0,22.35,17.35,CREAM,7.85,.19)
    for i in range(0,len(outline),3):
        x,z=outline[i]
        beam((x*1.015,5.35,z*1.017),(x*1.015,56.34,z*1.017),.16,GOLD)
        end=(-1.3+x*.79,80.14,z*.79)
        beam((x*1.015,56.34,z*1.017),end,.16,GOLD)
        tip=80.3+(x+11)*.40
        beam(end,(end[0],tip,end[2]),.115,GOLD)
        if i%2==0:
            beam((end[0],tip-.56,end[2]),(end[0],tip,end[2]),.132,IVORY,"light")
    rim=[(-1.3+x*.79,80.3+(x+11)*.40,z*.79) for x,z in outline]
    for i,a in enumerate(rim):
        beam(a,rim[(i+1)%len(rim)],.12,IVORY,"light")
    plant_room(-1.1,80.14,-1,8,5)


for name, build in [("tidal_exchange",tidal),("meridian",meridian),("biscayne_house",biscayne),
                    ("prism",prism),("azul_court",azul),("solstice",solstice)]:
    parts={}
    build()
    (OUT/(name+".json")).write_text(json.dumps(parts,separators=(",",":")),encoding="utf-8")
