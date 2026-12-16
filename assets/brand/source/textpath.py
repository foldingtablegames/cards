import uharfbuzz as hb
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
import os
F=os.environ.get('BRAND_FONTS',os.path.join(os.path.dirname(os.path.abspath(__file__)),'fonts'))+'/'
_cache={}
def _load(name):
    if name not in _cache:
        p=F+name+'.ttf'
        blob=hb.Blob.from_file_path(p); face=hb.Face(blob); font=hb.Font(face)
        tt=TTFont(p); _cache[name]=(font,tt,tt.getGlyphSet(),tt['head'].unitsPerEm)
    return _cache[name]
def text_path(name,text,size,x=0,y=0,tracking=0.0):
    """tracking in em units (e.g. -0.02). returns (d, width)"""
    font,tt,gs,upem=_load(name)
    buf=hb.Buffer(); buf.add_str(text); buf.guess_segment_properties()
    hb.shape(font,buf,{"kern":True,"liga":True})
    s=size/upem; order=tt.getGlyphOrder(); pen=SVGPathPen(gs,lambda v: f"{v:.2f}".rstrip('0').rstrip('.'))
    cx=0
    infos,poss=buf.glyph_infos,buf.glyph_positions
    for i,(inf,pos) in enumerate(zip(infos,poss)):
        g=order[inf.codepoint]
        tp=TransformPen(pen,(s,0,0,-s,x+(cx+pos.x_offset)*s,y-pos.y_offset*s))
        gs[g].draw(tp)
        cx+=pos.x_advance
        if i<len(infos)-1: cx+=tracking*upem
    return pen.getCommands(), cx*s
def cap_height(name,size):
    font,tt,gs,upem=_load(name); return tt['OS/2'].sCapHeight*size/upem
