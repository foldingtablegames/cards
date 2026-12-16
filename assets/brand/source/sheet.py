import sys, re, os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from textpath import text_path
import resvg_py
OUT=sys.argv[1]
C=dict(ink='#1F1E1C',paper='#F1EEE7',chalk='#FAF8F4',stone='#D9D4CA',graphite='#6E6B65',red='#A9554A',felt='#5A6B5F')
from textpath import F
FONTS=[f'{F}{n}.ttf' for n in ['inter-latin-400-normal','inter-latin-500-normal','inter-latin-600-normal','inter-tight-latin-400-normal','inter-tight-latin-600-normal']]
def emb(name,x,y,w):
    s=open(f'{OUT}/svg/{name}.svg').read()
    vw,vh=map(float,re.search(r'viewBox="0 0 ([\d.]+) ([\d.]+)"',s).groups()); h=w*vh/vw
    s=re.sub(r'<svg [^>]*?width="[^"]*" height="[^"]*"',f'<svg xmlns="http://www.w3.org/2000/svg" x="{x}" y="{y}" width="{w}" height="{h:.1f}"',s,count=1); return s,h
def render(name,svg,w):
    open(f'{OUT}/png/{name}.png','wb').write(bytes(resvg_py.svg_to_bytes(svg_string=svg,width=w,font_files=FONTS,skip_system_fonts=True)))
    open(f'{OUT}/svg/{name}.svg','w').write(svg)
def T(x,y,t,size=16,fill=C['ink'],fam='Inter',wt=400,ls=0,anchor='start'):
    return f'<text x="{x}" y="{y}" font-family="{fam}" font-weight="{wt}" font-size="{size}" fill="{fill}" letter-spacing="{ls}" text-anchor="{anchor}">{t}</text>'
# ---------- social card ----------
M=72
d,_=text_path('inter-tight-latin-600-normal','Folding Table',128,M-6,420,-0.03)
logo,_=emb('mark-light',M-18*1.6,M-18*1.6,108*1.6)
sc=(f'<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="630" viewBox="0 0 1200 630">'
    f'<rect width="1200" height="630" fill="{C["paper"]}"/>{logo}'
    f'<path fill="{C["ink"]}" d="{d}"/>'
    +T(M,490,'Classic card games in your browser.',32,C['ink'],'Inter',500)
    +T(M,532,'No accounts, no downloads. Free and open source.',32,C['graphite'])
    +f'<rect x="{M}" y="{630-M}" width="{1200-2*M}" height="2" fill="{C["stone"]}"/>'
    +T(1200-M,M+16,'Hearts · Spades · Euchre · Cribbage',18,C['graphite'],'Inter',500,0.4,'end')
    +T(1200-M,M+44,'Gin Rummy · Solitaire · Hold’em',18,C['graphite'],'Inter',500,0.4,'end')
    +'</svg>')
render('social-card-1200x630',sc,1200)
# ---------- brand sheet ----------
W=1600; P=96; col=(W-2*P)
def label(y,t): return T(P,y,t.upper(),13,C['graphite'],'Inter',600,1.6)+f'<rect x="{P}" y="{y+14}" width="{col}" height="1" fill="{C["stone"]}"/>'
b=[]; y=P
b.append(T(P,y+40,'Folding Table',56,C['ink'],'Inter Tight',600,-1.2))
b.append(T(W-P,y+40,'Brand assets · Draft 1 · December 2026',16,C['graphite'],'Inter',400,0,'end'))
y+=110
b.append(label(y,'01  Logo')); y+=48
half=(col-24)/2
b.append(f'<rect x="{P}" y="{y}" width="{half}" height="300" fill="{C["chalk"]}"/>')
b.append(f'<rect x="{P+half+24}" y="{y}" width="{half}" height="300" fill="{C["ink"]}"/>')
s,h=emb('logo-project-horizontal-light',P+60,0,half-120); b.append(s.replace(f'y="0"',f'y="{y+(300-h)/2:.1f}"',1))
s,h=emb('logo-project-horizontal-dark',P+half+24+60,0,half-120); b.append(s.replace(f'y="0"',f'y="{y+(300-h)/2:.1f}"',1))
y+=324
q=(col-3*24)/4
tiles=[('logo-app-horizontal-light',C['chalk']),('logo-project-stacked-light',C['chalk']),('mark-mono',C['chalk']),('mark-mono-paper',C['felt'])]
for i,(n,bg) in enumerate(tiles):
    x=P+i*(q+24); b.append(f'<rect x="{x}" y="{y}" width="{q}" height="260" fill="{bg}"/>')
    wfit=q-80 if 'horizontal' in n else (150 if 'stacked' in n else 170)
    s,h=emb(n,0,0,wfit)
    if h>220: wfit*=220/h; s,h=emb(n,0,0,wfit)
    b.append(s.replace('x="0" y="0"',f'x="{x+(q-wfit)/2:.1f}" y="{y+(260-h)/2:.1f}"',1))
y+=260+16
for i,t in enumerate(['App lockup (two lines)','Stacked lockup','Mark, one color','Mark, reversed']):
    b.append(T(P+i*(q+24),y+14,t,14,C['graphite']))
y+=70
# construction
b.append(label(y,'02  Mark construction')); y+=48
u=6; gx=P; gy=y+20
grid=''.join(f'<rect x="{gx+i*u*2}" y="{gy}" width="1" height="{90*u}" fill="{C["stone"]}"/>' for i in range(55))
grid+=''.join(f'<rect x="{gx}" y="{gy+j*u*2}" width="{108*u}" height="1" fill="{C["stone"]}"/>' for j in range(46))
b.append(f'<g>{grid}</g>')
b.append(f'<rect x="{gx+18*u}" y="{gy+18*u}" width="{72*u}" height="{54*u}" fill="none" stroke="{C["red"]}" stroke-dasharray="4 4" stroke-width="1"/>')
s,h=emb('mark-light',gx,gy+(90-54-36)/2*u+ (0),108*u); b.append(s)
tx=P+108*u+80; ty=y+40
notes=[('Grid','The mark sits on a 72 × 54 unit box: a 4:3 rectangle, like a card table seen side-on.'),
       ('Weight','Tabletop and legs are both 10 units thick. The legs cross at the centre and meet the floor flat.'),
       ('Clear space','Keep 18 units (a quarter of the mark’s width) clear on every side. The grid shows it; the dashed line is the mark’s box.'),
       ('Small sizes','Below 48 px use the heavier favicon cut (15-unit strokes), shown in section 05.'),
       ('Color','The tabletop is Table Red; everything else is Ink, or Paper on dark grounds. Never recolor the legs red.')]
for k,v in notes:
    b.append(T(tx,ty,k,16,C['ink'],'Inter',600)); 
    words=v.split(); line=''; yy=ty+26
    for w_ in words:
        if len(line+w_)>58: b.append(T(tx,yy,line.strip(),16,C['graphite'])); yy+=24; line=''
        line+=w_+' '
    b.append(T(tx,yy,line.strip(),16,C['graphite'])); ty=yy+40
y+=90*u+80
# palette
b.append(label(y,'03  Color')); y+=48
pal=[('Ink','ink','Text, mark, primary UI'),('Paper','paper','Main background'),('Chalk','chalk','Cards, raised surfaces'),('Stone','stone','Rules, borders, dividers'),('Graphite','graphite','Secondary text'),('Table Red','red','Accent; the tabletop'),('Felt','felt','Play surface, quiet fills')]
sw=(col-6*16)/7
for i,(n,k,r) in enumerate(pal):
    x=P+i*(sw+16)
    b.append(f'<rect x="{x}" y="{y}" width="{sw}" height="160" fill="{C[k]}" stroke="{C["stone"] if k in ("paper","chalk") else C[k]}"/>')
    b.append(T(x,y+190,n,16,C['ink'],'Inter',600)); b.append(T(x,y+214,C[k].upper(),15,C['graphite'],'Inter',500,0.4))
    b.append(T(x,y+238,r,13,C['graphite']))
y+=300
# type
b.append(label(y,'04  Typography')); y+=60
b.append(T(P,y+60,'Inter Tight Semibold',64,C['ink'],'Inter Tight',600,-1.4))
b.append(T(P,y+100,'Display and logo. Tight tracking (−2%), sentence case, flush left, ragged right.',16,C['graphite']))
b.append(T(P,y+170,'Inter Regular and Medium for interface text and body copy.',28,C['ink'],'Inter',400))
b.append(T(P,y+206,'Aa Bb Cc Dd Ee 0123456789',28,C['ink'],'Inter',500))
b.append(T(P,y+246,'Both are open source (SIL Open Font License), so they can ship with the GPL app.',16,C['graphite']))
y+=300
# icons
b.append(label(y,'05  App icons and favicon')); y+=48
x=P
for n,s_ in [('icon-light',200),('icon-dark',200),('icon-maskable',200),('favicon',64),('favicon',32),('favicon',16)]:
    s,h=emb(n,x,y+(200-s_),s_); b.append(s); x+=s_+32
b.append(T(P,y+230,'Light (default), dark, maskable (Android safe zone), favicon at 64, 32 and 16 px.',14,C['graphite']))
y+=290
H=y+P-40
sheet=(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><rect width="{W}" height="{H}" fill="{C["paper"]}"/>'+''.join(b)+'</svg>')
render('brand-sheet',sheet,W)
