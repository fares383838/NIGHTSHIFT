"""Bake Ocean Drive's shared architectural modules and sky noise (stdlib only)."""
from collections import defaultdict
from pathlib import Path
import json
import math
import random
import struct
import zlib

OUT = Path(__file__).resolve().parents[1] / "assets/environment/miami"
TAU = math.tau
WHITE, IVORY, INK = "f3dfc3", "fff0d4", "263940"
CYAN, PINK, GOLD = "41ffe2", "ff3080", "ffba53"
# Pure white identifies repaintable stucco in the hotel material. Trim is ivory.
STUCCO = "ffffff"
SIGNS = ("PALM HOTEL", "SUNSET", "OCEAN DRIVE", "MIAMI BEACH",
         "SOUTH BEACH", "PALM TERRACE", "CLUB 80", "CORAL HOTEL")
METAL, GLASS, BULB = "metal", "glass", "tube"
surfaces = defaultdict(lambda: [[], [], [], []])
modules = []
blob = bytearray()
views, accessors = [], []


def unit(v):
    n = math.hypot(*v)
    return tuple(a / n for a in v)


def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def face(points, color, material):
    pos, normals, colors, indices = surfaces[material]
    a, b, c = points[:3]
    normal = unit(cross(tuple(y-x for x,y in zip(a,b)), tuple(y-x for x,y in zip(a,c))))
    start = len(pos)
    rgb = [int(color[i:i+2],16)/255 for i in (0,2,4)]
    linear = tuple(round(255*((v+.055)/1.055)**2.4) if v>.04045 else round(255*v/12.92) for v in rgb)+(255,)
    for point in points:
        pos.append(point)
        normals.append(normal)
        colors.append(linear)
    for i in range(1,len(points)-1):
        indices.extend([start,start+i,start+i+1])


def box(x,y,z,w,h,d,color,mat="plaster"):
    pts = [(x+dx*w/2,y+dy*h/2,z+dz*d/2) for dx in (-1,1) for dy in (-1,1) for dz in (-1,1)]
    for ring in [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]:
        face([pts[i] for i in ring], color, mat)


def rod(a,b,r,color,mat="plaster",sides=8,top=None):
    axis = unit(tuple(y-x for x,y in zip(a,b)))
    u = unit(cross(axis,(0,1,0) if abs(axis[1]) < .9 else (1,0,0)))
    v = cross(axis,u)
    rings=[]
    for center,radius in [(a,r),(b,r if top is None else top)]:
        rings.append([tuple(center[j]+radius*(math.cos(i*TAU/sides)*u[j]+math.sin(i*TAU/sides)*v[j]) for j in range(3)) for i in range(sides)])
    face(list(reversed(rings[0])),color,mat)
    face(rings[1],color,mat)
    for i in range(sides):
        j=(i+1)%sides
        face([rings[0][i],rings[0][j],rings[1][j],rings[1][i]],color,mat)


def disc(x,y,z,r,h,color,mat="plaster",sides=12,top=None):
    rod((x,y,z),(x,y+h,z),r,color,mat,sides,top)


# Coordinates across each letter and up, in half-height units.
GLYPH = dict(P=["00043443423202"], A=["002440","1131"], L=["040040"],
 M=["0004224440"], H=["0004","0242","4044"], O=["100103143443413010"],
 T=["0444","2420"], E=["44040040","0242"], S=["44140403123241403000"],
 U=["040111304144"], N=["00044044"], D=["00043443413000"], R=["0004344342320240"],
 I=["0444","2420","0040"], V=["042044"])
# Simple open paths keep the tube joints readable at a distance.
GLYPH.update(P=["00043443423202"], A=["002440","1131"], O=["100103143443413010"])
GLYPH.update(B=["000434434232023241403000"], C=["4314040311103041"],
             **{"8":["102030414232124323341404031212010010"], "0":["100103143443413010"]})
GLYPH["O"]=["100103143443413010"]
GLYPH["S"]=["44140403123241403000"]


def lettering(word, x,y,z, size, color):
    for n,ch in enumerate(word):
        for path in GLYPH.get(ch,[]):
            pts=[(x,y+int(path[i+1])*size*.25,z+(n*.84+int(path[i])*.16)*size) for i in range(0,len(path),2)]
            for a,b in zip(pts,pts[1:]):
                if a!=b:
                    rod(a,b,.045*size,color,BULB,6)


def umbrella(x,y,z,r,color):
    disc(x,y,z,.048,2.5,"9b7950",METAL)
    n=10
    hub=(x,y+2.72,z)
    for i in range(n):
        pts=[(x+r*math.cos(k*TAU/n), y+2.13, z+r*math.sin(k*TAU/n)) for k in (i,i+1)]
        tint=color if i%2==0 else IVORY
        face([hub,pts[1],pts[0]],tint,"plaster")
        face([pts[0],pts[1],(pts[1][0],pts[1][1]-.14,pts[1][2]),(pts[0][0],pts[0][1]-.14,pts[0][2])],tint,"plaster")


def hotel(style):
    col=STUCCO
    accent=[CYAN,PINK,GOLD,"bc7aff","ff8d5e",CYAN,PINK,GOLD][style]
    floors=[3,4,2,5,3,2,2,4][style]
    h=3.4+floors*2.85
    # Front elevation is x=0. The side street elevations have their own window bays.
    box(7,h/2,0,14,h,29,col)
    box(6,h+.28,0,15,.56,30,IVORY)
    # Different masses read from the highway even before lettering is legible.
    if style == 0:  # Rounded Streamline corner, continuous bands of glass.
        disc(1,0,7,3.05,h+.75,col,sides=20)
    elif style == 1:  # Stepped ziggurat with a narrow illuminated crown.
        for i in range(3):
            box(6,h+.8+i*1.45,0,12-i*2,1.45,21-i*5,col)
    elif style == 2:  # Low glass pavilion with a long projecting roof.
        box(4,h+.65,0,16,.42,32,IVORY)
        box(7,h+1.8,0,10,1.9,18,"a9d6db",GLASS)
    elif style == 3:  # Asymmetric fluted Deco tower.
        for i in range(3):
            height=h+6.2-i*1.65
            box(1.1,height*.5,-10+i*1.38,3,height,1.26,col)
            box(-.44,height*.5,-10+i*1.38,.10,height,.12,accent,BULB)
    elif style == 4:  # Twin ocean-liner drums framing a recessed entry.
        for end in (-10,10):
            disc(1.6,0,end,3.4,h+1.3,col,sides=16)
            disc(1.6,h+1.32,end,3.56,.29,IVORY,sides=16)
    elif style == 5:  # Stepped rooftop terrace with pergola and garden.
        box(8,h+1.,3,8,2,13,col)
        for z in (-10,-5):
            box(4,h+1.35,z,.25,2.7,.25,WHITE)
            box(9,h+1.35,z,.25,2.7,.25,WHITE)
        for i in range(6):
            box(6.5,h+2.76,-10+i,5.9,.22,.32,WHITE)
        umbrella(3,h+.58,9,2.1,PINK)
        for z in (-2,10):
            disc(9,h+.59,z,1.,.58,IVORY)
            rod((9,h+1,z),(9.35,h+4.5,z),.17,"b78967",sides=7,top=.11)
            for leaf in range(9):
                a=TAU*leaf/9
                tip=(9.35+2.2*math.cos(a),h+4,z+2.2*math.sin(a))
                base=(9.35,h+4.5,z)
                mid=(9.35+math.cos(a),h+4.95,z+math.sin(a))
                for side in (-1,1):
                    edge=(mid[0]+side*.31*math.sin(a),mid[1],mid[2]-side*.31*math.cos(a))
                    face([base,mid,edge] if side>0 else [base,edge,mid],"599e86","plaster")
                    face([mid,tip,edge] if side>0 else [mid,edge,tip],"599e86","plaster")
    elif style == 6:  # Club with a circular upper dance hall and cantilevered canopy.
        disc(6,h+.4,0,6.8,2.7,"9ccbd6",GLASS,24)
        disc(6,h+3.1,0,7.1,.45,col,sides=24)
        for i in range(3):
            box(-2.1,3.65+i*.35,0,5.2-i*.7,.16,20-i*1.6,accent,BULB)
    else:  # Staggered pair of wings and vertical blade fins.
        for z,rise in [(-8,2.4),(7,5.4)]:
            box(7,h+rise*.5,z,10,rise,11,col)
            box(7,h+rise,z,10.4,.32,11.4,IVORY)
        for z in (-9,-6,-3,0,3,6,9):
            box(-.6,h*.52,z,1.5,h*.96,.28,IVORY)
    for floor in range(floors):
        y=3.65+floor*2.85
        if style in (0,4):
            ends = (7,) if style == 0 else (-10,10)
            for end in ends:
                radius = 3.12 if style == 0 else 3.46
                cx = 1 if style == 0 else 1.6
                disc(cx,y,end,radius+.12,.25,WHITE,sides=16)
                disc(cx,y+.27,end,radius,1.22,"80b2ba",GLASS,sides=16)
        box(7,y-.15,0,14.6,.26,29.7,IVORY)
        for side in (-1,1):
            for i in range(5):
                bx=1.6+i*2.65
                box(bx,y+1,side*14.53,1.98,1.67,.11,INK)
                box(bx,y+1,side*14.61,1.72,1.43,.08,"688e9a",GLASS)
                box(bx,y+1,side*14.68,.07,1.45,.08,WHITE)
        for i,z in enumerate((-12,-8.3,-4.6,-.9,2.8,11.8)):
            box(-.08,y+1,z,.16,1.98,2.97,INK)
            box(-.19,y+1,z,.12,1.78,2.68,"7b9da3",GLASS)
            box(-.27,y+1,z,.09,1.8,.075,WHITE)
            if style in (2,6):
                box(-.36,y+1,z,.16,1.74,3.62,"90bfc7",GLASS)
                continue
            if style in (1,3,7) and i%2 == 1:
                continue
            box(-.75,y-.06,z,1.65,.22,3.34,WHITE)
            box(-1.52,y+.73,z,.09,.10,3.26,IVORY,METAL)
            for edge in (-1,1):
                box(-.84,y+.73,z+edge*1.58,1.46,.09,.09,IVORY,METAL)
            for rail in (-1.54,-.52,.52,1.54):
                box(-1.52,y+.35,z+rail,.07,.72,.065,WHITE,METAL)
    # Lobby glazing, brass mullions, interior lamps, marquee and ribbed tower.
    for i in range(10):
        z=-13.0+i*2.8
        box(-.09,1.55,z,.18,2.75,2.69,INK)
        box(-.2,1.55,z,.08,2.45,2.49,["cb8e54","748e92","da9973"][i%3],"storefront")
        box(-.27,2.60,z,.11,.14,2.18,"ffd89c",BULB)
        box(-.26,1.38,z,.1,.07,2.48,"ab8664",METAL)
    box(-2,3.18,-5,5.2,.47,13,IVORY)
    box(-4.62,3.18,-5,.08,.13,13,accent,BULB)
    for z in (-10,.1):
        disc(-4.05,0,z,.17,3,WHITE)
        disc(-4.05,.2,z,.19,.25,"b38765",METAL)
    for z in (-3,-2.4,-1.8):
        box(-.58,h*.62,z,1.25,h*.84,.32,IVORY)
        box(-1.22,h*.68,z,.07,h*.72,.07,accent,BULB)
    word=SIGNS[style]
    width=(len(word)*.84-.15)*1.18
    # Lift signs above the cornice and contrast the tubes against enamel.
    sign_x=-2.1 if style!=2 else -3.95
    box(sign_x,h+1.9,1,.56,2.14,width+1.8,"487984" if style%2==0 else "945875")
    lettering(word,sign_x-.33,h+1.34,1-width*.5,1.18,accent)
    for yy in (h+.95,h+2.85):
        box(sign_x-.33,yy,1,.09,.07,width+1.6,accent,BULB)
    for z in (5.8,11.9):
        umbrella(-4.5,.03,z,1.63,col)
        disc(-4.5,.81,z,.68,.08,"cbab83")
        for side in (-1,1):
            box(-4.5,.48,z+side*.96,.65,.14,.54,"9a704f")
            box(-4.5,.72,z+side*1.18,.65,.51,.1,col)
            disc(-4.5,.0,z+side*.96,.08,.44,INK,METAL)


def beach():
    for z in (-3.2,3):
        umbrella(0,0,z,1.75,"38bbae" if z>0 else "fc815e")
        for x in (-1.9,1.85):
            box(x,.27,z,.79,.15,1.94,IVORY)
            box(x,.53,z+.74,.8,.53,.18,"639a98")
            for side in (-.65,.66):
                box(x,.12,z+side,.66,.24,.12,"936e54")


def street():
    disc(0,0,0,.27,.36,INK,METAL)
    disc(0,.36,0,.115,3.6,"45595c",METAL,10,.082)
    for side in (-1,1):
        rod((0,3.5,0),(0,3.97,side*.78),.07,"445959",METAL)
        disc(0,3.88,side*.78,.19,.10,INK,METAL)
        disc(0,3.98,side*.78,.19,.44,"ffce96",BULB,10,.29)
        disc(0,4.42,side*.78,.34,.18,INK,METAL,10,.07)
    # Hydrant with two hose outlets and domed cap.
    disc(.6,0,4,.21,.14,"ad5035")
    disc(.6,.14,4,.135,.55,"ea6244")
    disc(.6,.69,4,.17,.16,"d65138",sides=10,top=.07)
    rod((.6,.45,3.72),(.6,.45,4.28),.10,"bb4831",METAL)
    disc(.4,0,-5,.045,2.45,"7f8989",METAL)
    rod((.33,2.18,-5),(.46,2.18,-5),.48,"efb74a","plaster",4)
    box(.32,2.18,-5,.04,.08,.43,INK)
    box(.32,2.27,-4.84,.04,.21,.08,INK)


def lifeguard():
    teal,coral="57c6bc","fa8a79"
    for x in (-1.75,1.75):
        for z in (-1.4,1.4):
            box(x,1.1,z,.19,2.2,.19,WHITE)
        rod((x,.38,-1.4),(x,1.86,1.4),.075,WHITE)
    box(0,2.12,0,5.4,.27,4.7,teal)
    box(-.24,3.25,-.18,3.75,2.18,3.6,IVORY)
    for j in range(6):
        box(1.65,2.29+j*.16,-.18,.09,.055,3.61,teal)
    for z in (-1.29,-.17,.95):
        box(1.66,3.7,z,.08,.98,1.02,INK)
        box(1.72,3.7,z,.08,.8,.85,"5b909c",GLASS)
    for side in (-1,1):
        box(-.25,3.65,side*1.83-.18,2.65,.91,.09,"5b909c",GLASS)
        box(-.25,4.22,side*1.96-.18,3.1,.09,.61,coral)
    for side in (-1,1):
        edge=side*2.26
        face([(-2.55,4.39,edge),(-2.55,4.98,0),(2.42,4.98,0),(2.42,4.39,edge)],coral,"plaster")
        box(-.06,4.34,edge,5.12,.14,.14,IVORY)
    box(2.4,2.92,0,.10,.12,4.15,WHITE)
    for z in (-2.,-.68,.69,2.):
        box(2.4,2.55,z,.10,.83,.10,WHITE)
    for j in range(8):
        box(1.75,2.02-.245*j,2.25+j*.31,1.12,.16,.39,teal)
    for x in (1.16,2.34):
        rod((x,2.86,2.25),(x,1.13,4.42),.06,IVORY)
    for i in range(12):
        a,b=i*TAU/12,(i+1)*TAU/12
        rod((2.47,2.78+.31*math.cos(a),.31*math.sin(a)),(2.47,2.78+.31*math.cos(b),.31*math.sin(b)),.084,coral if i%3 else IVORY,sides=6)


def accessor(values,kind,fmt,typ,normalized=False):
    while len(blob)%4: blob.append(0)
    offset=len(blob)
    packer=struct.Struct("<"+fmt)
    for v in values: blob.extend(packer.pack(*v))
    views.append(dict(buffer=0,byteOffset=offset,byteLength=len(blob)-offset))
    a=dict(bufferView=len(views)-1,componentType=typ,count=len(values),type=kind)
    if normalized:a["normalized"]=True
    if kind=="VEC3" and fmt=="3f":
        a.update(min=list(map(min,zip(*values))),max=list(map(max,zip(*values))))
    accessors.append(a)
    return len(accessors)-1


materials=[]
for name,metal,rough in [("plaster",0,.71),(GLASS,.48,.17),(METAL,.65,.36),(BULB,0,.32),("storefront",0,.28)]:
    materials.append(dict(name=name,pbrMetallicRoughness=dict(metallicFactor=metal,roughnessFactor=rough)))
def finish(name):
    primitives=[]
    for mat,(pos,norm,col,idx) in surfaces.items():
        prim=dict(attributes=dict(POSITION=accessor(pos,"VEC3","3f",5126),NORMAL=accessor(norm,"VEC3","3f",5126),COLOR_0=accessor(col,"VEC4","4B",5121,True)),indices=accessor([(i,) for i in idx],"SCALAR","H",5123),material=next(i for i,m in enumerate(materials) if m["name"]==mat))
        primitives.append(prim)
    modules.append(dict(name=name,primitives=primitives)); surfaces.clear()


def sky_noise():
    # Periodic, multi-octave cloud density and erosion fields. Both tile across the dome.
    rng=random.Random(5721)
    def field():
        return [[rng.random() for _ in range(n*n)] for n in (4,8,16,32,64)]
    fields=[field(),field()]
    def value(layers,x,y):
        result=0
        for j,arr in enumerate(layers):
            n=4<<j
            xx,yy=x*n,y*n
            ix,iy=int(xx),int(yy)
            a,b=xx-ix,yy-iy
            a,b=a*a*(3-2*a),b*b*(3-2*b)
            lo=arr[(iy%n)*n+ix%n]*(1-a)+arr[(iy%n)*n+(ix+1)%n]*a
            hi=arr[((iy+1)%n)*n+ix%n]*(1-a)+arr[((iy+1)%n)*n+(ix+1)%n]*a
            result+=(lo*(1-b)+hi*b)*(.51**j)
        return max(0,min(255,round(result*129)))
    raw=bytearray()
    for y in range(256):
        raw.append(0)
        for x in range(256):
            r,g=(value(f,x/256,y/256) for f in fields)
            raw.extend((r,g,(r+g)//2))
    def chunk(tag,b):
        return struct.pack(">I",len(b))+tag+b+struct.pack(">I",zlib.crc32(tag+b))
    (OUT/"sunset_clouds.png").write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",256,256,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(raw,9))+chunk(b"IEND",b""))


if __name__=="__main__":
    for style in range(len(SIGNS)):
        hotel(style)
        # Bake trim and glazing into the opaque facade surface. Alpha tags glass
        # for the material response; no transparent pass or extra surface needed.
        dst=surfaces["plaster"]
        for material in (METAL, GLASS):
            pos,norm,col,idx=surfaces.pop(material)
            offset=len(dst[0])
            dst[0].extend(pos)
            dst[1].extend(norm)
            dst[2].extend([(*rgba[:3],64) for rgba in col] if material==GLASS else col)
            dst[3].extend(index+offset for index in idx)
        finish("Hotel%d"%style)
    beach(); finish("BeachClub")
    street(); finish("Promenade")
    lifeguard(); finish("Lifeguard")
    doc=dict(asset=dict(version="2.0"),scene=0,scenes=[dict(nodes=list(range(len(modules))))],
             nodes=[dict(mesh=i,name=m["name"]) for i,m in enumerate(modules)],meshes=modules,
             materials=materials,accessors=accessors,bufferViews=views,buffers=[dict(byteLength=len(blob))])
    hdr=json.dumps(doc,separators=(",",":")).encode()
    hdr+=b" "*(-len(hdr)%4); blob.extend(bytes(-len(blob)%4))
    (OUT/"ocean_drive.glb").write_bytes(struct.pack("<4sII",b"glTF",2,28+len(hdr)+len(blob))+struct.pack("<I4s",len(hdr),b"JSON")+hdr+struct.pack("<I4s",len(blob),b"BIN\0")+blob)
    sky_noise()
