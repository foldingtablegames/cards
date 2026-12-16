import sys, os, io, json, re, shutil, glob
sys.path.insert(0,'/tmp/brand/src')
import resvg_py
from PIL import Image
from textpath import text_path
OUT=sys.argv[1]
C=dict(ink='#1F1E1C',paper='#F1EEE7',chalk='#FAF8F4',stone='#D9D4CA',graphite='#6E6B65',red='#A9554A',felt='#5A6B5F')
def mark(top,legs,x,y,s,bold=False):
    t,a,b=(15,6,21) if bold else (10,10,20)
    return (f'<g transform="translate({x:.2f},{y:.2f}) scale({s:.4f})"><rect width="72" height="{t}" fill="{top}"/>'
            f'<polygon fill="{legs}" points="{a},{t} {a+(b-a)},{t} {72-a},54 {72-b},54"/>'
            f'<polygon fill="{legs}" points="{72-b},{t} {72-a},{t} {b},54 {a},54"/></g>')
def svg(w,h,body,bg=None):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">'+(f'<rect width="{w}" height="{h}" fill="{bg}"/>' if bg else '')+body+'</svg>'
def icon(bg,frac,S,top=C['red'],legs=C['ink'],bold=False):
    s=frac*S/72; return svg(S,S,mark(top,legs,(S-72*s)/2,(S-54*s)/2,s,bold),bg)
def png(s,w): return Image.open(io.BytesIO(bytes(resvg_py.svg_to_bytes(svg_string=s,width=w))))
def mk(p): os.makedirs(os.path.dirname(p),exist_ok=True); return p
def ic(w,bg=C['paper'],frac=0.62,**k): return png(icon(bg,frac,1024,bold=w<48,**k) if w>=48 else icon(bg,0.86,1024,bold=True,**k),w)
# Android legacy mipmaps + adaptive layers
for d,w in dict(mdpi=48,hdpi=72,xhdpi=96,xxhdpi=144,xxxhdpi=192).items():
    ic(w).save(mk(f'{OUT}/icons/android/mipmap-{d}/ic_launcher.png'))
    fg=png(svg(1080,1080,mark(C['red'],C['ink'],(1080-72*7.0)/2,(1080-54*7.0)/2,7.0)),w*108//48)  # 108dp layer, safe zone 66dp
    fg.save(mk(f'{OUT}/icons/android/mipmap-{d}/ic_launcher_foreground.png'))
    # monochrome (Android 13 themed icons)
    png(svg(1080,1080,mark('#000','#000',(1080-72*7.0)/2,(1080-54*7.0)/2,7.0)),w*108//48).save(mk(f'{OUT}/icons/android/mipmap-{d}/ic_launcher_monochrome.png'))
open(mk(f'{OUT}/icons/android/README.md'),'w').write('Adaptive icon: background color #F1EEE7 (values/ic_launcher_background.xml), foreground = ic_launcher_foreground.png, monochrome = ic_launcher_monochrome.png. Legacy: ic_launcher.png.\n')
# iOS AppIcon (no alpha)
ios=[(20,[1,2,3]),(29,[1,2,3]),(40,[1,2,3]),(60,[2,3]),(76,[1,2]),(83.5,[2]),(1024,[1])]
imgs=[]
for pt,scales in ios:
    for sc in scales:
        px=int(pt*sc); fn=f'Icon-App-{pt:g}x{pt:g}@{sc}x.png'
        ic(px).convert('RGB').save(mk(f'{OUT}/icons/ios/AppIcon.appiconset/{fn}'))
        idiom='ios-marketing' if pt==1024 else ('ipad' if pt in (76,83.5) else 'universal')
        imgs.append({'filename':fn,'idiom':idiom,'platform':'ios','scale':f'{sc}x','size':f'{pt:g}x{pt:g}'})
json.dump({'images':imgs,'info':{'author':'xcode','version':1}},open(f'{OUT}/icons/ios/AppIcon.appiconset/Contents.json','w'),indent=2)
# macOS (rounded-rect squircle-ish plate with margin, per macOS grid: 824/1024 plate)
def mac(S):
    p=S*100/1024; r=S*185/1024; w=S-2*p
    s=0.60*w/72
    body=f'<rect x="{p}" y="{p}" width="{w}" height="{w}" rx="{r}" fill="{C["paper"]}"/>'+mark(C['red'],C['ink'],(S-72*s)/2,(S-54*s)/2,s,bold=S<64)
    return png(svg(S,S,body),S)
macimgs=[]
for pt in (16,32,128,256,512):
    for sc in (1,2):
        fn=f'app_icon_{pt*sc}.png'; mac(pt*sc).save(mk(f'{OUT}/icons/macos/AppIcon.appiconset/{fn}'))
        macimgs.append({'filename':fn,'idiom':'mac','scale':f'{sc}x','size':f'{pt}x{pt}'})
json.dump({'images':macimgs,'info':{'author':'xcode','version':1}},open(f'{OUT}/icons/macos/AppIcon.appiconset/Contents.json','w'),indent=2)
# Windows ico + Linux png
big=ic(256); big.save(mk(f'{OUT}/icons/windows/app_icon.ico'),sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)],append_images=[ic(w) for w in (16,24,32,48,64,128)])
for w in (16,24,32): ic(w).save(f'/tmp/brand/w{w}.png')
for w in (64,128,256,512): ic(w).save(mk(f'{OUT}/icons/linux/folding-table-{w}.png'))
# Web
W=f'{OUT}/icons/web'
for w in (16,32,48): ic(w).save(mk(f'{W}/favicon-{w}.png'))
ic(48).save(f'{W}/favicon.ico',sizes=[(16,16),(32,32),(48,48)],append_images=[ic(16),ic(32)])
ic(180).convert('RGB').save(f'{W}/apple-touch-icon.png')
for w in (192,512): ic(w).save(f'{W}/Icon-{w}.png'); ic(w,frac=0.50).save(f'{W}/Icon-maskable-{w}.png')
open(f'{W}/favicon.svg','w').write(icon(C['paper'],0.86,64,bold=True))
open(f'{W}/safari-pinned-tab.svg','w').write(svg(72,72,mark('#000','#000',0,9,1)))
json.dump({'name':'Folding Table','short_name':'Folding Table','description':'Classic card games in your browser. No accounts, no downloads.',
  'start_url':'.','display':'standalone','background_color':C['paper'],'theme_color':C['paper'],'orientation':'any',
  'icons':[{'src':'icons/Icon-192.png','sizes':'192x192','type':'image/png'},{'src':'icons/Icon-512.png','sizes':'512x512','type':'image/png'},
           {'src':'icons/Icon-maskable-192.png','sizes':'192x192','type':'image/png','purpose':'maskable'},{'src':'icons/Icon-maskable-512.png','sizes':'512x512','type':'image/png','purpose':'maskable'}]},
  open(f'{W}/manifest.json','w'),indent=2)
# Banners: GitHub social preview 1280x640, README header 1600x400 light/dark
FONTS=[f'/tmp/brand/fonts/{n}.ttf' for n in ['inter-latin-400-normal','inter-latin-500-normal','inter-tight-latin-600-normal']]
def T(x,y,t,size,fill,wt=400,anchor='start'): return f'<text x="{x}" y="{y}" font-family="Inter" font-weight="{wt}" font-size="{size}" fill="{fill}" text-anchor="{anchor}">{t}</text>'
def render(p,s,w): open(mk(p),'wb').write(bytes(resvg_py.svg_to_bytes(svg_string=s,width=w,font_files=FONTS,skip_system_fonts=True)))
M=80; d,_=text_path('inter-tight-latin-600-normal','Folding Table',136,M-6,440,-0.03)
gh=svg(1280,640,mark(C['red'],C['ink'],M,M,1.6)+f'<path fill="{C["ink"]}" d="{d}"/>'
   +T(M,512,'Classic card games in your browser.',34,C['ink'],500)+T(M,556,'No accounts, no downloads. Free and open source.',34,C['graphite']),C['paper'])
render(f'{OUT}/banners/github-social-preview-1280x640.png',gh,1280); open(f'{OUT}/svg/github-social-preview.svg','w').write(gh)
for th,(bg,fg,sub,legs) in dict(light=(C['paper'],C['ink'],C['graphite'],C['ink']),dark=(C['ink'],C['paper'],'#A9A59C',C['paper'])).items():
    d,_=text_path('inter-tight-latin-600-normal','Folding Table',96,M+72*2.2+48,M+72+56,-0.03)
    s=svg(1600,400,mark(C['red'],legs,M,M+54,2.2)+f'<path fill="{fg}" d="{d}"/>'
          +T(M+72*2.2+52,M+72+56+64,'Classic card games in your browser. No accounts.',28,sub),bg)
    render(f'{OUT}/banners/readme-header-{th}.png',s,1600)
# Fonts
F=mk(f'{OUT}/fonts/x')
for n in ['inter-latin-400-normal','inter-latin-500-normal','inter-latin-600-normal','inter-tight-latin-400-normal','inter-tight-latin-600-normal']:
    shutil.copy(f'/tmp/brand/fonts/{n}.ttf',f'{OUT}/fonts/'); 
    w=glob.glob(f'/tmp/brand/fonts/*/package/files/{n}.woff2')[0]; shutil.copy(w,f'{OUT}/fonts/')
shutil.copy(glob.glob('/tmp/brand/fonts/fontsource-inter-5*/package/LICENSE')[0],f'{OUT}/fonts/OFL-Inter.txt')
shutil.copy(glob.glob('/tmp/brand/fonts/fontsource-inter-tight*/package/LICENSE')[0],f'{OUT}/fonts/OFL-InterTight.txt')
# Tokens
os.makedirs(f'{OUT}/tokens',exist_ok=True)
names=dict(ink='Ink',paper='Paper',chalk='Chalk',stone='Stone',graphite='Graphite',red='Table Red',felt='Felt')
json.dump({k:{'name':names[k],'hex':v} for k,v in C.items()},open(f'{OUT}/tokens/colors.json','w'),indent=2)
open(f'{OUT}/tokens/colors.css','w').write(':root {\n'+''.join(f'  --ft-{k}: {v};\n' for k,v in C.items())+'  --ft-font-display: "Inter Tight", "Helvetica Neue", Arial, sans-serif;\n  --ft-font-ui: "Inter", "Helvetica Neue", Arial, sans-serif;\n}\n')
dart='// Folding Table brand palette. Generated from assets/brand/tokens.\nimport \'dart:ui\';\n\nabstract final class BrandColors {\n'+''.join(f'  static const {("tableRed" if k=="red" else k)} = Color(0xFF{v[1:].upper()});\n' for k,v in C.items())+'}\n'
open(f'{OUT}/tokens/brand_colors.dart','w').write(dart)
