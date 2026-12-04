#!/usr/bin/env python3
"""Make all icons in logo/icons/ from logo/talon-logo.svg.
Run from anywhere: python3 logo/src/make-icons.py
Needs: PIL, google-chrome, systemd-run. Temp files go to <repo>/.tmp/."""
import os, re, subprocess, json
from pathlib import Path
from PIL import Image

LOGO = Path(__file__).resolve().parent.parent
ROOT = LOGO.parent
TMP = ROOT / '.tmp' / 'icons'
OUT = LOGO / 'icons'
TMP.mkdir(parents=True, exist_ok=True); (ROOT / '.tmp' / 'tmp').mkdir(exist_ok=True); OUT.mkdir(exist_ok=True)
PALE = '#f4f2fb'
MASTER = 1024

src = (LOGO / 'talon-logo.svg').read_text()
vx, vy, vw, vh = map(float, re.search(r'viewBox="([^"]+)"', src).group(1).split())
body = re.search(r'<svg[^>]*>(.*)</svg>', src, re.S).group(1)

# Tight bounding box of the polygons, plus 0.25 for the 0.5 seam strokes.
pts = [tuple(map(float, q.split(','))) for m_ in re.findall(r'points="([^"]+)"', src) for q in m_.split()]
bx0 = min(p[0] for p in pts) - 0.25; bx1 = max(p[0] for p in pts) + 0.25
by0 = min(p[1] for p in pts) - 0.25; by1 = max(p[1] for p in pts) + 0.25
bw = bx1 - bx0; bcx = (bx0 + bx1) / 2; bcy = (by0 + by1) / 2

def square(logo_frac, bg=None):
    """Square SVG, logo centred. The logo bbox width is logo_frac of the side
    (1.0 = bbox touches left and right edges). bg is a colour or None."""
    side = bw / logo_frac
    x0 = bcx - side / 2; y0 = bcy - side / 2
    f = lambda v: ('%.2f' % v).rstrip('0').rstrip('.')
    rect = f'\n  <rect x="{f(x0)}" y="{f(y0)}" width="{f(side)}" height="{f(side)}" fill="{bg}"/>' if bg else ''
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{f(x0)} {f(y0)} {f(side)} {f(side)}">'
            f'{rect}{body.rstrip()}\n</svg>\n')

# name -> (svg text, is_opaque)
svgs = {
    'favicon':  square(1.0),                 # transparent, no side margin
    'apple':    square(0.76, PALE),          # 12% padding
    'maskable': square(0.64, PALE),          # logo inside the central 80% safe zone
    'square':   square(0.80, PALE),          # social avatar, 10% margin
}
(OUT / 'favicon.svg').write_text(svgs['favicon'])
(OUT / 'logo-square.svg').write_text(svgs['square'])

def render(name, svg):
    svgf = TMP / f'{name}.svg'; svgf.write_text(svg)
    page = TMP / f'{name}.html'
    page.write_text(f'<!DOCTYPE html><html><body style="margin:0;background:transparent">'
                    f'<img src="{svgf.name}" style="display:block;width:{MASTER}px;height:{MASTER}px"></body></html>')
    png = TMP / f'{name}.png'
    env = dict(os.environ, TMPDIR=str(ROOT / '.tmp' / 'tmp'))
    subprocess.run(['systemd-run', '--user', '--scope', '--quiet', '-p', 'MemoryMax=6G', '-p', 'MemorySwapMax=0',
        'timeout', '120', 'google-chrome', '--headless=new', '--disable-gpu', '--hide-scrollbars',
        '--allow-file-access-from-files', f'--user-data-dir={ROOT}/.tmp/chrome-icons',
        '--default-background-color=00000000', f'--window-size={MASTER},{MASTER}',
        f'--screenshot={png}', f'file://{page}'], env=env, check=True, stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
    im = Image.open(png).convert('RGBA')
    assert im.size == (MASTER, MASTER), im.size
    return im

m = {k: render(k, v) for k, v in svgs.items()}
sm = lambda k, n: m[k].resize((n, n), Image.LANCZOS)

for n in (16, 32, 48):
    sm('favicon', n).save(OUT / f'favicon-{n}x{n}.png')
# ico: save the largest source and let PIL scale to each size from the 1024 master (LANCZOS)
m['favicon'].save(OUT / 'favicon.ico', sizes=[(16, 16), (32, 32), (48, 48)])
sm('apple', 180).convert('RGB').save(OUT / 'apple-touch-icon.png')
sm('favicon', 192).save(OUT / 'icon-192.png')
sm('favicon', 512).save(OUT / 'icon-512.png')
sm('maskable', 512).convert('RGB').save(OUT / 'icon-maskable-512.png')
sm('square', 512).convert('RGB').save(OUT / 'logo-square-512.png')
sm('square', 1024).convert('RGB').save(OUT / 'logo-square-1024.png')

# Social preview: 1280x640 (GitHub repository social preview), content inside the central 1200x600.
(TMP / 'social.svg').write_text(svgs['favicon'])
(TMP / 'social.html').write_text(
    '<!DOCTYPE html><html><body style="margin:0;width:1280px;height:640px;background:%s;display:flex;align-items:center;'
    'justify-content:flex-start;padding-left:120px;box-sizing:border-box;font-family:Inter,\'Helvetica Neue\',Arial,sans-serif;color:#2b1457">'
    '<img src="social.svg" style="width:360px;height:360px;flex:none">'
    '<div style="margin-left:60px"><div style="font-size:150px;font-weight:700;line-height:1;letter-spacing:-2px">Talon</div>'
    '<div style="font-size:36px;margin-top:24px;line-height:1.3;white-space:nowrap">tln: community package and<br>compiler manager for Roc</div></div>'
    '</body></html>' % PALE)
subprocess.run(['systemd-run', '--user', '--scope', '--quiet', '-p', 'MemoryMax=6G', '-p', 'MemorySwapMax=0',
    'timeout', '120', 'google-chrome', '--headless=new', '--disable-gpu', '--hide-scrollbars',
    '--allow-file-access-from-files', f'--user-data-dir={ROOT}/.tmp/chrome-social', '--window-size=1280,640',
    f'--screenshot={TMP / "social.png"}', f'file://{TMP / "social.html"}'],
    env=dict(os.environ, TMPDIR=str(ROOT / '.tmp' / 'tmp')), check=True, stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
_sp = Image.open(TMP / 'social.png').convert('RGB'); assert _sp.size == (1280, 640), _sp.size
_sp.save(OUT / 'social-preview.png')

(OUT / 'site.webmanifest').write_text(json.dumps({
    'name': 'Talon', 'short_name': 'Talon',
    'icons': [
        {'src': 'icon-192.png', 'sizes': '192x192', 'type': 'image/png'},
        {'src': 'icon-512.png', 'sizes': '512x512', 'type': 'image/png'},
        {'src': 'icon-maskable-512.png', 'sizes': '512x512', 'type': 'image/png', 'purpose': 'maskable'}],
    'theme_color': '#7c38f5', 'background_color': PALE, 'display': 'standalone'}, indent=2) + '\n')
print('done:', *sorted(p.name for p in OUT.iterdir()))
