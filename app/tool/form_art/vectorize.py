"""Turns colour-keyed PNGs from the image model into style-free vector assets.

The placeholder colours in the PNGs are only labels: black = figure, mid grey = kit
(equipment + floor), and one pure colour per muscle group in the muscle map. Each label
becomes a named SVG path; the app paints them with design tokens.

Usage (needs `pip install potracer numpy pillow`):
  python3 vectorize.py form <exercise-id> <frame1.png> <frame2.png> [<frame3.png>]
  python3 vectorize.py muscles <muscles.png>
Writes into ../../assets/form/.
"""
import json
import os
import sys

import numpy as np
import potrace
from PIL import Image

OUTPUT_FOLDER = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'form')

# Layer name -> the colour that marks it in the PNG.
FORM_LAYER_COLOURS = {'figure': '000000', 'kit': '9A9A9A'}
MUSCLE_LAYER_COLOURS = {
    'chest': 'FF0000', 'shF': '00FF00', 'shS': '0000FF', 'shB': 'FFFF00',
    'armF': 'FF00FF', 'armB': '00FFFF', 'forearms': '800000', 'belly': '008000',
    'sides': '000080', 'upBack': '808000', 'lats': '800080', 'lowBack': '008080',
    'glutes': 'FF8000', 'thighF': '8000FF', 'thighB': '0080FF', 'calves': 'FF0080',
    'body': '9A9A9A',
}

# How far a pixel may be from its layer's colour, summed over red, green and blue.
FORM_COLOUR_TOLERANCE = 60
MUSCLE_COLOUR_TOLERANCE = 50
MIN_ALPHA = 128

# Traced specks smaller than this many pixels are dropped.
FORM_SPECK_SIZE = 40
MUSCLE_SPECK_SIZE = 80
CURVE_TOLERANCE = 0.4

MIN_FIGURE_PIXELS = 2000
MIN_FLOOR_PIXELS = 200


def vectorize_form(exercise_id, frame_paths):
    """Writes <exercise-id>.json and prints each frame's floor row, to compare their alignment."""
    frames = []
    floor_rows = []
    first_size = None

    for path in frame_paths:
        masks, size = read_layer_masks(path, FORM_LAYER_COLOURS, FORM_COLOUR_TOLERANCE)
        first_size = first_size or size
        assert size == first_size, f'{path}: frame size differs'
        assert masks['figure'].sum() > MIN_FIGURE_PIXELS, f'{path}: no figure found'

        frames.append(trace_layers(masks, FORM_SPECK_SIZE))
        floor_rows.append(find_floor_row(masks['kit']))

    width, height = first_size
    write_asset(f'{exercise_id}.json', {'w': width, 'h': height, 'frames': frames})
    print(json.dumps({'id': exercise_id, 'floor_rows': floor_rows}))


def vectorize_muscles(path):
    """Writes muscles.json, with one layer per muscle group."""
    masks, (width, height) = read_layer_masks(path, MUSCLE_LAYER_COLOURS, MUSCLE_COLOUR_TOLERANCE)
    write_asset('muscles.json', {'w': width, 'h': height, 'layers': trace_layers(masks, MUSCLE_SPECK_SIZE)})


def read_layer_masks(path, layer_colours, tolerance):
    """Returns a True/False pixel mask per layer, and the image's (width, height)."""
    pixels = np.asarray(Image.open(path).convert('RGBA')).astype(int)
    rgb = pixels[..., :3]
    is_opaque = pixels[..., 3] > MIN_ALPHA

    masks = {}
    for layer, hex_colour in layer_colours.items():
        colour_distance = np.abs(rgb - parse_hex_colour(hex_colour)).sum(-1)
        masks[layer] = (colour_distance < tolerance) & is_opaque

    height, width = pixels.shape[:2]
    return masks, (width, height)


def parse_hex_colour(hex_colour):
    return np.array([int(hex_colour[start:start + 2], 16) for start in (0, 2, 4)])


def trace_layers(masks, speck_size):
    return {layer: trace_mask(mask, speck_size) for layer, mask in masks.items()}


def trace_mask(mask, speck_size):
    """Absolute M/L/C/Z path data only: the app's parser reads just these."""
    if not mask.any():
        return ''

    # potracer traces the False pixels.
    curves = potrace.Bitmap(~mask).trace(turdsize=speck_size, opttolerance=CURVE_TOLERANCE)

    commands = []
    for curve in curves:
        commands.append(f'M{format_point(curve.start_point)}')
        for segment in curve.segments:
            commands.append(format_segment(segment))
        commands.append('Z')
    return ''.join(commands)


def format_segment(segment):
    end = format_point(segment.end_point)
    if segment.is_corner:
        return f'L{format_point(segment.c)}L{end}'
    return f'C{format_point(segment.c1)} {format_point(segment.c2)} {end}'


def format_point(point):
    return f'{point.x:.0f} {point.y:.0f}'


def find_floor_row(kit_mask):
    """The row with the most kit pixels, or None when no row is wide enough to be a floor."""
    pixels_per_row = kit_mask.sum(1)
    if pixels_per_row.max() <= MIN_FLOOR_PIXELS:
        return None
    return int(np.argmax(pixels_per_row))


def write_asset(file_name, content):
    os.makedirs(OUTPUT_FOLDER, exist_ok=True)
    with open(os.path.join(OUTPUT_FOLDER, file_name), 'w') as file:
        json.dump(content, file, separators=(',', ':'))


if __name__ == '__main__':
    command = sys.argv[1]
    if command == 'form':
        vectorize_form(sys.argv[2], sys.argv[3:])
    else:
        vectorize_muscles(sys.argv[2])
