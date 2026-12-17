# Form art: visual language and prompts

Every form graphic is a side-view pictogram, stored as style-free vector layers
(`figure`, `kit`). Colours in the prompts are only labels; the app paints the layers
with design tokens (see lib/ui/form_art.dart).

Rules:
- Strict side view facing right; full body; no face, hair, clothing detail, text, arrows or shadows.
- Figure = one solid pure black (#000000) silhouette. Equipment and the floor = flat mid grey (#9A9A9A).
- 1:1, 1K, transparent background. Floor line at ~88% of image height; figure centered.
- 2 frames: start and end position. 3 only when the midpoint teaches something (e.g. a lunge step, a deadlift knee pass).
- Frame 1 by `google/nano-banana-3` (text to image); later frames by `google/nano-banana-3/edit`
  with frame 1 as the only reference, so scale, floor and equipment stay put.
- A set is accepted only when every frame's floor row matches (vectorize.py prints it) and
  the feet/hands that should stay still do.

## Frame 1 prompt (text to image)

```
Exercise form diagram, <START|TOP|...> position of a <EXERCISE NAME>: <precise body position, grip and equipment setup>.

STYLE (must be followed exactly): flat 2D pictogram illustration, strict side view facing right, full body visible. The person is a single solid pure black (#000000) silhouette shape with smooth geometric rounded limbs, simple round head, NO face, NO hair detail, NO clothing detail, NO outlines, NO shading, NO gradients. All equipment (<list the equipment in this exercise>) is flat solid mid grey (#9A9A9A), simple geometric shapes, no shading. A thin flat mid grey (#9A9A9A) floor line spans the bottom. Transparent background. NO text, NO labels, NO arrows, NO shadows. The floor line is at 88% of image height; the figure (and equipment) is horizontally centered and fills about 75% of the image height or 80% of its width, whichever is reached first.
```
Settings: resolution 1K, aspect_ratio 1:1, output_format png, background transparent, thinking_level medium.

## Later frame prompt (edit, image_urls = [frame 1 url])

```
Redraw this exact exercise diagram showing the <END|BOTTOM|MID> position of the <exercise>: <precise body position>.

Keep EVERYTHING else identical to the reference: same side view facing right, same flat pure black (#000000) silhouette figure with no face and no detail, same flat mid grey (#9A9A9A) <equipment> and floor line, same figure size and proportions, the floor line in exactly the same place, <the parts that stay still> in exactly the same spot, transparent background, no text, no arrows, no shadows.
```

## Muscle map
One colour-keyed image (front and back figures) split into one layer per muscle group by
vectorize.py (`MUSCLE_KEYS`). See manifest.json for its prompt.
