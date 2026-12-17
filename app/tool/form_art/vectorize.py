"""Turns colour-keyed PNGs from the image model into style-free vector assets.

The placeholder colours in the PNGs are only labels: black = figure, mid grey = kit
(equipment + floor), and one pure colour per muscle group in the muscle map. Each label
becomes a named SVG path; the app paints them with design tokens.

Usage (needs `pip install potracer numpy pillow`):
  python3 vectorize.py form <exercise-id> <frame1.png> <frame2.png> [<frame3.png>]
  python3 vectorize.py muscles <muscles.png>
Writes into ../../assets/form/.
"""
import json, os, sys
import numpy as np
import potrace
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'form')
FORM_KEYS = {'figure': '000000', 'kit': '9A9A9A'}
MUSCLE_KEYS = {
    'chest': 'FF0000', 'shF': '00FF00', 'shS': '0000FF', 'shB': 'FFFF00',
    'armF': 'FF00FF', 'armB': '00FFFF', 'forearms': '800000', 'belly': '008000',
    'sides': '000080', 'upBack': '808000', 'lats': '800080', 'lowBack': '008080',
    'glutes': 'FF8000', 'thighF': '8000FF', 'thighB': '0080FF', 'calves': 'FF0080',
    'body': '9A9A9A',
}


def masks(path, keys, tol):
    im = np.asarray(Image.open(path).convert('RGBA')).astype(int)
    rgb, a = im[..., :3], im[..., 3]
    out = {}
    for name, hexc in keys.items():
        c = np.array([int(hexc[i:i + 2], 16) for i in (0, 2, 4)])
        out[name] = (np.abs(rgb - c).sum(-1) < tol) & (a > 128)
    return out, im.shape[1], im.shape[0]


def trace(mask, turd):
    """Absolute M/L/C/Z path data only: the app's parser reads just these."""
    if not mask.any():
        return ''
    plist = potrace.Bitmap(~mask).trace(turdsize=turd, opttolerance=0.4)  # potracer traces False pixels
    d = []
    for curve in plist:
        s = curve.start_point
        d.append(f'M{s.x:.0f} {s.y:.0f}')
        for seg in curve.segments:
            if seg.is_corner:
                d.append(f'L{seg.c.x:.0f} {seg.c.y:.0f}L{seg.end_point.x:.0f} {seg.end_point.y:.0f}')
            else:
                d.append(f'C{seg.c1.x:.0f} {seg.c1.y:.0f} {seg.c2.x:.0f} {seg.c2.y:.0f} {seg.end_point.x:.0f} {seg.end_point.y:.0f}')
        d.append('Z')
    return ''.join(d)


def floor_row(kit):
    rows = kit.sum(1)
    return int(np.argmax(rows)) if rows.max() > 200 else None


def form(ex_id, frames):
    out, info, size = [], [], None
    for f in frames:
        m, w, h = masks(f, FORM_KEYS, 60)
        size = size or (w, h)
        assert (w, h) == size, f'{f}: frame size differs'
        assert m['figure'].sum() > 2000, f'{f}: no figure found'
        out.append({k: trace(v, 40) for k, v in m.items()})
        info.append(floor_row(m['kit']))
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, f'{ex_id}.json'), 'w') as fh:
        json.dump({'w': size[0], 'h': size[1], 'frames': out}, fh, separators=(',', ':'))
    print(json.dumps({'id': ex_id, 'floor_rows': info}))


def muscles(path):
    m, w, h = masks(path, MUSCLE_KEYS, 50)
    with open(os.path.join(OUT, 'muscles.json'), 'w') as fh:
        json.dump({'w': w, 'h': h, 'layers': {k: trace(v, 80) for k, v in m.items()}}, fh, separators=(',', ':'))


if __name__ == '__main__':
    if sys.argv[1] == 'form':
        form(sys.argv[2], sys.argv[3:])
    else:
        muscles(sys.argv[2])
