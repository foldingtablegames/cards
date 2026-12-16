import sys, os, json, io
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from textpath import text_path
import resvg_py
from PIL import Image
OUT=sys.argv[1]; os.makedirs(OUT+'/svg',exist_ok=True); os.makedirs(OUT+'/png',exist_ok=True)
C=dict(ink='#1F1E1C',paper='#F1EEE7',chalk='#FAF8F4',stone='#D9D4CA',graphite='#6E6B65',red='#A9554A',felt='#5A6B5F')
B600='inter-tight-latin-600-normal'; B400='inter-tight-latin-400-normal'
FS=22/0.72754  # cap height 22 units
def mark(top,legs,x=0,y=0,s=1):
    # content box 72 x 54 at origin
    return (f'<g transform="translate({x:.2f},{y:.2f}) scale({s:.4f})">'
            f'<rect x="0" y="0" width="72" height="10" fill="{top}"/>'
            f'<polygon fill="{legs}" points="10,10 20,10 62,54 52,54"/>'
            f'<polygon fill="{legs}" points="52,10 62,10 20,54 10,54"/></g>')
def mark_bold(top,legs,x=0,y=0,s=1):
    return (f'<g transform="translate({x:.2f},{y:.2f}) scale({s:.4f})">'
            f'<rect x="0" y="0" width="72" height="15" fill="{top}"/>'
            f'<polygon fill="{legs}" points="6,15 21,15 66,54 51,54"/>'
            f'<polygon fill="{legs}" points="51,15 66,15 21,54 6,54"/></g>')
def svg(w,h,body,bg=None):
    b=f'<rect width="{w}" height="{h}" fill="{bg}"/>' if bg else ''
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w:g}" height="{h:g}" viewBox="0 0 {w:g} {h:g}">{b}{body}</svg>'
def save(name,s,pngs=()):
    open(f'{OUT}/svg/{name}.svg','w').write(s)
    for w in pngs:
        open(f'{OUT}/png/{name}-{w}.png','wb').write(bytes(resvg_py.svg_to_bytes(svg_string=s,width=w)))
def text(t,x,y,font=B600,fill=None,size=FS,tr=-0.02):
    d,w=text_path(font,t,size,x,y,tr); return f'<path fill="{fill}" d="{d}"/>',w
PAD=18
themes={'light':dict(top=C['red'],legs=C['ink'],t1=C['ink'],t2=C['graphite'],bg=None),
        'dark':dict(top=C['red'],legs=C['paper'],t1=C['paper'],t2='#A9A59C',bg=None),
        'mono':dict(top=C['ink'],legs=C['ink'],t1=C['ink'],t2=C['ink'],bg=None),
        'mono-paper':dict(top=C['paper'],legs=C['paper'],t1=C['paper'],t2=C['paper'],bg=None)}
for th,T in themes.items():
    # mark only
    save(f'mark-{th}',svg(72+2*PAD,54+2*PAD,mark(T['top'],T['legs'],PAD,PAD)),(256,1024))
    # horizontal lockups: app (Folding / Table) and project (Folding Table / Games)
    for nm,l1,l2,f2,c2 in [('app','Folding','Table',B600,'t1'),('project','Folding Table','Games',B400,'t2')]:
        x=PAD+72+18
        p1,w1=text(l1,x,PAD+22,B600,T['t1']); p2,w2=text(l2,x,PAD+54,f2,T[c2])
        W=x+max(w1,w2)+PAD
        save(f'logo-{nm}-horizontal-{th}',svg(round(W,1),54+2*PAD,mark(T['top'],T['legs'],PAD,PAD)+p1+p2),(1200,))
    # stacked project
    lines=[('Folding',B600,'t1'),('Table',B600,'t1'),('Games',B400,'t2')]
    body=mark(T['top'],T['legs'],PAD,PAD); y=PAD+54+24+22; wm=72
    for t,f,c in lines:
        p,w=text(t,PAD,y,f,T[c]); body+=p; wm=max(wm,w); y+=32
    save(f'logo-project-stacked-{th}',svg(round(PAD*2+wm,1),y-32+PAD,body),(800,))
    # one-line wordmarks
    for nm,parts in [('app',[('Folding Table',B600,'t1')]),('project',[('Folding Table',B600,'t1'),('Games',B400,'t2')])]:
        x=PAD; body=''
        for i,(t,f,c) in enumerate(parts):
            p,w=text(t,x,PAD+22,f,T[c]); body+=p; x+=w+FS*0.28
        save(f'wordmark-{nm}-{th}',svg(round(x-FS*0.28+PAD,1),22+2*PAD,body),(1200,))
# app icons
def icon(bg,top,legs,frac,S=1024,m=None):
    s=frac*S/72; x=(S-72*s)/2; y=(S-54*s)/2
    return svg(S,S,(m or mark)(top,legs,x,y,s),bg)
icons={'icon-light':icon(C['paper'],C['red'],C['ink'],0.62),
       'icon-dark':icon(C['ink'],C['red'],C['paper'],0.62),
       'icon-maskable':icon(C['paper'],C['red'],C['ink'],0.50),
       'favicon':icon(C['paper'],C['red'],C['ink'],0.86,m=mark_bold)}
for n,s in icons.items(): save(n,s)
R=lambda s,w: Image.open(io.BytesIO(bytes(resvg_py.svg_to_bytes(svg_string=s,width=w))))
for w in (180,192,512,1024): R(icons['icon-light'],w).save(f'{OUT}/png/icon-light-{w}.png')
for w in (192,512,1024): R(icons['icon-dark'],w).save(f'{OUT}/png/icon-dark-{w}.png')
for w in (192,512): R(icons['icon-maskable'],w).save(f'{OUT}/png/icon-maskable-{w}.png')
for w in (16,32,48): R(icons['favicon'],w).save(f'{OUT}/png/favicon-{w}.png')
R(icons['favicon'],256).save(f'{OUT}/png/favicon.ico',sizes=[(16,16),(32,32),(48,48)])
json.dump({'colors':C},open(f'{OUT}/colors.json','w'),indent=2)
