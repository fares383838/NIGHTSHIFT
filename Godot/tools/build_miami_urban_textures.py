#!/usr/bin/env python3
"""Generate four matched toroidal ground layers from scratch (NumPy/SciPy/Pillow).

Run in a working directory OUT, then use build_miami_urban_atlas.gd to bake the
two native Godot texture arrays from the eight lossless staging PNGs.
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

N = 384
RNG = np.random.default_rng(22064017)
X, Y = np.meshgrid(np.arange(N, dtype=np.float32), np.arange(N, dtype=np.float32))
SPECS = (('asphalt',1.80), ('cement',2.18), ('turf',.86), ('granite',1.96))

def grid(n):
    source = RNG.uniform(-1, 1, (n,n)).astype(np.float32)
    return map_coordinates(source, [Y * n/N, X * n/N], order=3, mode='grid-wrap').astype(np.float32)

def grain(scale):
    a=gaussian_filter(RNG.standard_normal((N,N)).astype(np.float32),scale,mode='wrap')
    return np.clip(a/a.std(),-2.7,2.7)

def flecks(count, radii, weights):
    cx=RNG.uniform(0,N,count); cy=RNG.uniform(0,N,count)
    r=RNG.uniform(*radii,count)
    s=RNG.uniform(*weights,count)
    aspect=RNG.uniform(.52,1.35,count)
    ij=np.arange(-int(max(radii)+1),int(max(radii)+2))
    texture=np.zeros((N,N), np.float32)
    for xo in ij:
        for yo in ij:
            x=cx.astype(int)+xo
            y=cy.astype(int)+yo
            dist=((x-cx)/(r*aspect))**2+((y-cy)/r)**2
            mask=np.maximum(1-dist,0).astype(np.float32)
            np.add.at(texture,(y%N,x%N),s*mask)
    return np.clip(texture,-1.,1.)

def tile_asphalt():
    clouds=grid(5)*.49+grid(12)*.27+grid(29)*.18
    rocks=flecks(12800,(.52,2.8),(.11,.76))
    porous=flecks(5500,(.58,2.48),(.26,.86))
    mineral=grain(.57)
    oxidation=np.clip((clouds+.57)*.8,0,1)
    color=np.array([.205,.218,.222])+ cloud_rgb(clouds,.037)
    color=color + rocks[...,None]*np.array([.225,.207,.185])-porous[...,None]*np.array([.067,.070,.075])
    color+=grain(1.7)[...,None]*.026+mineral[...,None]*.017
    relief = .00135*rocks-.00128*porous+.00054*mineral+.0009*clouds
    rough = .87+.045*clouds-.042*porous+.085*rocks
    return color, relief, rough

def tile_cement():
    inclusions=flecks(7000,(.48,2.23),(.11,.87))
    pores=flecks(7000,(.45,1.78),(.11,.76))
    shell=flecks(210,(1.9,4.2),(.18,.70))
    clouds=grid(6)*.54+grid(11)*.26+grid(22)*.16+grid(52)*.11
    brush=np.sin((Y*69+X*3+np.sin(X*(2*np.pi/N)*7)*1.0)*2*np.pi/N).astype(np.float32)
    sharp=grain(.57); broad=grain(2.2)
    color=np.array([.519,.507,.472])+ clouds[...,None]*np.array([.098,.091,.070])
    color=color-pores[...,None]*np.array([.209,.208,.190])+inclusions[...,None]*np.array([.080,.087,.089])
    color=color+shell[...,None]*np.array([.072,.061,.043])+(.027*sharp+.021*broad+.015*brush)[...,None]
    relief=.00138*inclusions-.00214*pores+.00024*brush+.00063*sharp+.0017*clouds
    rough = .82+.040*inclusions+.026*sharp+.054*clouds-.075*pores
    return color, relief, rough

def turf_blades():
    # Draw lofting leaf shapes and their little central veins on a periodic grid.
    # Young blades darker at soil level, waxy sun-facing tops lightly tinted.
    count = 62000
    xs=RNG.uniform(0,N,count); ys=RNG.uniform(0,N,count)
    theta=RNG.uniform(-np.pi,np.pi,count)
    lengths=RNG.uniform(2.8,16,count); width=RNG.uniform(.50,1.96,count)
    brights=RNG.uniform(.10,.99,count)
    rank=RNG.uniform(.03,1.0,count)
    visible=np.zeros((N,N),np.float32)
    albedo=np.zeros((N,N),np.float32)
    height=np.zeros((N,N),np.float32)
    for k in range(count):
        xx=xs[k]; yy=ys[k]; length=lengths[k]; angle=theta[k]
        wi=width[k]; hi=rank[k]
        rx=length*np.cos(angle); ry=length*np.sin(angle)
        left=int(min(xx,xx+rx)-wi-2); right=int(max(xx,xx+rx)+wi+3)
        low=int(min(yy,yy+ry)-wi-2); high=int(max(yy,yy+ry)+wi+3)
        xx0=np.arange(left,right); yy0=np.arange(low,high)
        xp=xx0[None,:]-xx; yp=yy0[:,None]-yy
        along=(xp*rx+yp*ry)/(length*length)
        dist=np.abs((yp*rx-xp*ry)/length - wi*.65*np.sin(along*2.7))
        half=wi*(.40+.60*np.sin(np.clip(along,0,1)*2.65))*(1.-np.power(np.clip(along,0,1),2.6)) 
        a=np.clip(.55+half-dist,0,1)*np.clip(along*length+.5,0,1)*np.clip((1-along)*length+.5,0,1)
        j,i=np.ix_(yy0%N,xx0%N)
        occupied=visible[j,i]
        a*=np.where(hi>=occupied,1.,.04)
        if a.max()<=0: continue
        pigment=(.41+.34*brights[k])*(.55+.45*np.clip(along,0,1))
        pigment+=.12*np.maximum(0,1-dist*1.35)
        albedo[j,i]=albedo[j,i]*(1-a)+pigment*a
        height[j,i]=height[j,i]*(1-a)+a*np.clip(along,.08,.91)*hi
        visible[j,i]=np.maximum(occupied,hi*a)
    return albedo, height

def tile_turf():
    # Tightly cut, fully green lawn. Restrict changes to blade and tuft scale,
    # avoid any soil/dry-brown masks or low spatial frequency blotches.
    global RNG
    prior_rng = RNG
    RNG = np.random.default_rng(74620831)
    leaf, moss = turf_blades()
    tip = np.clip((leaf-.42)*2.9,-1,1)
    tuft = np.clip(grid(24)*.72 + grid(51)*.28,-1,1)
    detail = np.clip(grain(.74),-2.0,2.0)
    # Centre is #26512B in sRGB; the fine variations stay within fresh
    # emerald/meadow greens instead of pushing toward yellow at the tips.
    color = np.array([38.,81.,43.])/255. + tip[...,None]*np.array([7.,13.,8.])/255.
    color += (tuft*4.10+detail*.96)[...,None]*np.array([.72,1.58,.85])/255.
    relief = .00160*moss + .00018*detail + .00020*tuft
    rough = np.clip(.887-.024*tip+.006*tuft,.85,.92)
    RNG = prior_rng
    # Advance the historical shared stream by the original turf builder's
    # draw counts so a full bake does not change the unrelated granite.
    for _ in range(7):
        RNG.uniform(0, 1, 62000)
    for n in (5,10,28,62,8):
        RNG.uniform(0,1,(n,n))
    for _ in range(2):
        RNG.standard_normal((N,N))
    return color, relief, rough

def tile_granite():
    crystals=flecks(18500,(.40,2.6),(.07,.88))
    pinholes=flecks(4400,(.45,2.7),(.07,.92))
    bronze=flecks(1800,(.52,1.85),(.08,.70))
    quartz=flecks(3600,(.53,2.4),(.13,.74))
    silica=grain(.61)
    clouds=grid(5)*.42+grid(13)*.29+grid(39)*.19
    tone=np.array([.400,.404,.391])+clouds[...,None]*np.array([.124,.126,.118])
    tone=tone+crystals[...,None]*np.array([.079,.077,.063])-pinholes[...,None]*np.array([.173,.168,.153])
    tone=tone+bronze[...,None]*np.array([.145,.101,.063])+quartz[...,None]*.108+silica[...,None]*.022
    relief=.00167*crystals-.00158*pinholes+.0013*clouds+.00049*silica
    rough=.83+.085*crystals+.047*clouds-.069*quartz
    return tone, relief, rough

def cloud_rgb(field, strength):
    return field[...,None]*strength

def pack(out, name, metres, builder):
    rgb, relief, rough=builder()
    scale=metres/N
    gx = -(np.roll(relief,-1,axis=1)-np.roll(relief,1,axis=1))/(2*scale)
    gy = -(np.roll(relief,-1,axis=0)-np.roll(relief,1,axis=0))/(2*scale)
    normalizer=1/np.sqrt(1+gx*gx+gy*gy)
    # PBR packing: red/green = signed normal XY; blue = linear roughness;
    # alpha = physical terrain relief in an 8 mm range around grey.
    nrh=np.stack([gx*normalizer*.5+.5,gy*normalizer*.5+.5,rough,relief/.008+.44],axis=-1)
    as_bytes=lambda v: np.round(np.clip(v,0,1)*255).astype(np.uint8)
    Image.fromarray(as_bytes(rgb),'RGB').save(out/f'{name}-albedo.png',compress_level=8)
    Image.fromarray(as_bytes(nrh),'RGBA').save(out/f'{name}-nrh.png',compress_level=8)

if __name__ == '__main__':
    args=argparse.ArgumentParser()
    args.add_argument('out',type=Path)
    args.add_argument("--only-turf",action="store_true",help="Re-bake only the turf layer.")
    options=args.parse_args()
    p=options.out
    p.mkdir(parents=True,exist_ok=True)
    for (name,metres),builder in zip(SPECS,(tile_asphalt,tile_cement,tile_turf,tile_granite)):
        if options.only_turf and name != "turf":
            continue
        pack(p,name,metres,builder)
        print(name,metres,flush=True)
