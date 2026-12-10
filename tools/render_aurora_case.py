#!/usr/bin/env python3
"""Generate the two shared original R36S case textures. No per-game renders."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from make_brand_logos import official_art
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"src/assets/aurora_case"
W,H=256,352
S=3
def font(size,bold=False):
    path="/usr/share/fonts/truetype/dejavu/DejaVuSans"+("-Bold" if bold else "")+".ttf"
    try: return ImageFont.truetype(path,size*S)
    except OSError: return ImageFont.load_default()
def rect(d,xy,fill,outline=None,width=1,r=0):
    xy=tuple(round(v*S) for v in xy)
    if r: d.rounded_rectangle(xy,radius=r*S,fill=fill,outline=outline,width=max(1,width*S))
    else: d.rectangle(xy,fill=fill,outline=outline,width=max(1,width*S))
def poly(d,pts,fill):
    d.polygon([(round(x*S),round(y*S)) for x,y in pts],fill=fill)
def text(d,xy,s,size,col,bold=False):
    d.text(tuple(round(v*S) for v in xy),s,font=font(size,bold),fill=col)
def render(out=OUT):
    out.mkdir(parents=True,exist_ok=True)
    im=Image.new("RGBA",(W*S,H*S),(0,0,0,0));d=ImageDraw.Draw(im)
    # Shared alpha overlay: plastic perimeter remains opaque; the print area
    # is truly transparent from top to bottom, including behind both badges.
    rect(d,(0,0,W-1,H-1),"#9EAFC5",r=7)
    rect(d,(1,1,W-2,H-2),"#E3EDF8",outline="#5E7290",r=6)
    rect(d,(3,3,W-4,H-4),"#B3C5D9",outline="#F8FCFF",r=5)
    rect(d,(6,7,W-7,H-8),(0,0,0,0))
    # The purple label overlaps the art instead of reserving a full-width band.
    poly(d,[(7,7),(183,7),(183,17),(125,17),(114,38),(7,38)],"#4E8528")
    poly(d,[(7,7),(183,7),(172,12),(118,12),(107,32),(7,32)],"#80BD42")
    text(d,(13,7),"R36S",23,"#FFFFFF",True)
    text(d,(14,28),"PORTS BR STORE",7,"#FFFFFF",True)
    # Top right is completely clear; lower right uses the approved original logo.
    logo=official_art()
    logo.thumbnail((66*S,58*S),Image.Resampling.LANCZOS)
    im.alpha_composite(logo,(round(247*S-logo.width),round(344*S-logo.height)))
    # Bright plastic edge highlights are never painted over the main art.
    rect(d,(1,13,2,337),"#F4FAFF")
    rect(d,(253,11,254,339),"#CBD9ED")
    rect(d,(11,348,244,349),"#F4FAFF")
    front=im.resize((W,H),Image.Resampling.LANCZOS)
    for xy in ((15,60),(240,60),(15,331),(150,330),(160,30),(220,20),(128,175)):
        assert front.getpixel(xy)[3]==0,("art area is not transparent",xy)
    assert front.getpixel((20,20))[3]>250
    assert front.crop((180,285,248,346)).getchannel("A").getextrema()[1]>200
    front.save(out/"front.png",optimize=True)
    sw=40
    sp=Image.new("RGBA",(sw*S,H*S),(0,0,0,0));d=ImageDraw.Draw(sp)
    rect(d,(0,0,sw-1,H-1),"#B9C9DD",r=3)
    rect(d,(3,5,sw-4,H-6),"#28451C",outline="#FFFFFF")
    rect(d,(4,6,sw-5,44),"#77B53B")
    rect(d,(4,310,sw-5,344),"#4D8128")
    label=Image.new("RGBA",(280*S,28*S),(0,0,0,0));ld=ImageDraw.Draw(label)
    text(ld,(0,0),"R36S   PORTS BR STORE",14,"#F6F2FF",True)
    label=label.rotate(90,expand=True)
    sp.alpha_composite(label,(6*S,47*S))
    rect(d,(1,8,1,H-9),"#F8FCFF")
    rect(d,(sw-2,7,sw-2,H-8),"#7489A2")
    sp.resize((sw,H),Image.Resampling.LANCZOS).save(out/"spine.png",optimize=True)
if __name__=="__main__": render()
