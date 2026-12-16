import sys; sys.path.insert(0,'/tmp/brand/src')
import resvg_py
INK='#1F1E1C'; PAPER='#F1EEE7'; RED='#A9554A'; GREEN='#5A6B5F'; GREY='#8A877F'
def legs(c):
    return (f'<polygon fill="{c}" points="22,40 32,40 74,84 64,84"/>'
            f'<polygon fill="{c}" points="64,40 74,40 32,84 22,84"/>')
A=f'<rect x="12" y="30" width="72" height="10" fill="{RED}"/>'+legs(INK)
B=f'<rect x="12" y="30" width="72" height="10" fill="{INK}"/>'+legs(INK)+f'<rect x="40" y="16" width="16" height="14" fill="{RED}"/>'
C=f'<rect x="12" y="30" width="72" height="10" fill="{INK}"/>'+legs(INK)
D=f'<rect x="12" y="30" width="72" height="10" fill="{INK}"/>'+legs(GREY)
cells=''.join(f'<g transform="translate({i*110+7},7)"><rect width="96" height="96" fill="{PAPER}"/>{m}</g>' for i,m in enumerate([A,B,C,D]))
cells+=''.join(f'<g transform="translate({i*110+7},117)"><rect width="96" height="96" fill="{bg}"/>{m.replace(INK,fg)}</g>' for i,(m,bg,fg) in enumerate([(A,INK,PAPER),(B,GREEN,PAPER),(C,RED,PAPER),(D,GREEN,PAPER)]))
svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="440" height="224" viewBox="0 0 440 224"><rect width="440" height="224" fill="#fff"/>{cells}</svg>'
open('/tmp/brand/explore.png','wb').write(bytes(resvg_py.svg_to_bytes(svg_string=svg,zoom=2)))
