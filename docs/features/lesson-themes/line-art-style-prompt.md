# Line art in the "single-weight outline" style

I want you to draw line art in one specific style, so every drawing looks like it belongs to the same set. The style is calm, minimal and geometric: each object is reduced to the few outlines that make it recognisable, drawn in one colour with one line weight. Think of a thin gold line on a dark card. Four reference drawings are at the end. Match them.

Subjects to draw: [LIST THE OBJECTS HERE]

## What the style is

- **Outlines only.** Every shape is a stroked path with no fill. The one exception is a tiny solid dot (an eye, a star, a seed), 1.5 to 3 units in radius.
- **One line weight.** Every stroke is the same thickness, with round caps and round joins. Nothing is thicker for emphasis. The thickness does not scale with the drawing: a drawing shown at twice the size keeps the same line weight, so drawings of different sizes still match each other.
- **One colour.** Draw in `currentColor` so the drawing takes whatever colour it is placed in. Depth comes from opacity, never from a second colour, shading, gradients or hatching.
- **Two tiers of line.** The object's main outline is at full opacity. Secondary detail is the same line at reduced opacity:
  - 0.7 to 0.85 for a second part of the object (a smaller flame, a far wing, a strap)
  - 0.4 to 0.6 for inner detail (lines of text on a page, a fold, a seam, a ground line under the object)
  - 0.3 to 0.4 for the faintest hints (a highlight curve, a glow ring)
  Most drawings use full opacity plus one or two of these.
- **Few strokes.** Aim for 3 to 9 paths per drawing. Seven is typical. If a drawing needs more than 12, simplify the object instead.
- **Simple geometry.** Build from straight lines, circles, ellipses, arcs and smooth cubic curves. Prefer symmetry. Prefer a flat front or side view with no perspective. Corners are plain, and curves are single confident sweeps with no wobble or hand-drawn texture.
- **Open where it reads better.** A path does not have to close. A cup's handle, a rope, a stem or a wave is one open stroke.
- **Honest overlaps.** Shapes may overlap and their lines may cross (a head circle over a body outline). Do not mask or erase to hide the crossing; choose shapes so few crossings are needed.

## What makes a drawing work

- **Start from the silhouette.** Ask what single outline says "this object", draw that at full opacity, then add at most a handful of details that confirm it (a keyhole, a wick, three lines of text).
- **Add one small touch of life** where it helps, at reduced opacity: a ground line under a standing object, steam over a mug, a ripple under a boat, two short sound arcs beside a bell. One such touch, never several.
- **Leave it airy.** Keep generous gaps between parallel lines (at least 8 units on the 200-unit canvas), so the drawing stays clear when shown small.
- **Details that repeat are identical.** Rungs, strings, text lines, petals and window bars are evenly spaced copies.

## What to avoid

- Fills, shading, gradients, drop shadows, textures or hatching
- More than one line weight, or tapered and calligraphic strokes
- Perspective, 3D rendering or isometric views
- Faces with expressions, cartoon styling, or cute proportions
- Text or lettering inside the drawing
- Fine detail that vanishes at 60 pixels wide
- Decorative flourishes that do not help recognise the object

## Format

- One SVG per drawing, with `fill="none"`, `stroke="currentColor"`, `stroke-linecap="round"` and `stroke-linejoin="round"` on the root, and `stroke-width="2.6"` (in the drawing's own units).
- Size the canvas to the drawing: the longer side of the artwork is 200 units, with a 6-unit margin all round, so the `viewBox` is `0 0 W H` where the longer of W and H is 212. Round every coordinate to one decimal place.
- One `<path>` per stroke. Use absolute commands only (`M`, `L`, `C`, `Q`, `A`, `Z`). Draw a circle or ellipse as two arcs: `M cx+r,cy A r,r 0 1 0 cx-r,cy A r,r 0 1 0 cx+r,cy Z`.
- Put `opacity` on the path for secondary lines. For a solid dot, use `fill="currentColor" stroke="none"` on that path.
- A dashed line (a trail, a flight path) uses `stroke-dasharray`, with a short dash and a longer gap.
- Give each drawing a short lowercase id, a plain name, and 5 to 8 search tags.

## How to work

1. For each subject, decide the view and the silhouette first, and name the 3 to 9 strokes you will draw before writing any path.
2. Sketch on a simple 100 by 100 grid, then scale to the 212 canvas.
3. Render every drawing and look at it at about 150 pixels wide on a dark background, next to the reference drawings below. Check that it is recognisable at a glance, that nothing collides or crowds, and that it has the same weight and calm as the references.
4. Redraw any that read as something else (a horn that looks like a tusk, a towel that looks like a pipe). Say which ones you are least sure of.

## Reference drawings

These four are from the original set. They show the line weight, the opacity tiers, the stroke count and the level of detail to match.

### Tent
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 212 170.7" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">
  <path d="M27.7,164.7 L106,23.4 L184.3,164.7 Z"/>
  <path d="M86.4,164.7 L106,101.7 L125.6,164.7"/>
  <path d="M106,23.4 L106,6 L121.2,12.5 L106,19" opacity="0.7"/>
  <path d="M6,164.7 L206,164.7" opacity="0.5"/>
</svg>
```

### Coffee mug
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 181.8 212" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">
  <path d="M25.5,64.5 L25.5,162.1 C25.5,180.4 37.7,188.9 56,188.9 L117,188.9 C135.3,188.9 147.5,180.4 147.5,162.1 L147.5,64.5 Z"/>
  <path d="M147.5,86.5 C184,86.5 186.5,147.5 147.5,147.5"/>
  <path d="M62.1,47.5 C49.9,35.3 74.3,23.1 62.1,6" opacity="0.6"/>
  <path d="M86.5,47.5 C74.3,35.3 98.7,23.1 86.5,6"/>
  <path d="M110.9,47.5 C98.7,35.3 123.1,23.1 110.9,6" opacity="0.6"/>
  <path d="M6,198.7 Q86.5,213.3 167,198.7" opacity="0.6"/>
</svg>
```

### Key
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 212 95.3" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">
  <path d="M89.3,47.7 A41.7,41.7 0 1 0 6,47.7 A41.7,41.7 0 1 0 89.3,47.7 Z"/>
  <path d="M62.9,47.7 A15.3,15.3 0 1 0 32.4,47.7 A15.3,15.3 0 1 0 62.9,47.7 Z" opacity="0.5"/>
  <path d="M89.3,47.7 L206,47.7"/>
  <path d="M175.4,47.7 L175.4,78.2"/>
  <path d="M194.9,47.7 L194.9,69.9"/>
  <path d="M156,47.7 L156,64.3" opacity="0.7"/>
</svg>
```

### Anchor
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 133.9 212" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">
  <path d="M77.5,16.6 A10.6,10.6 0 1 0 56.3,16.6 A10.6,10.6 0 1 0 77.5,16.6 Z"/>
  <path d="M66.9,27.2 L66.9,206"/>
  <path d="M36.5,52.4 L97.4,52.4"/>
  <path d="M36.5,52.4 A2.6,2.6 0 1 0 31.2,52.4 A2.6,2.6 0 1 0 36.5,52.4 Z"/>
  <path d="M102.7,52.4 A2.6,2.6 0 1 0 97.4,52.4 A2.6,2.6 0 1 0 102.7,52.4 Z"/>
  <path d="M15.3,159.6 C23.2,191.4 47.1,206 66.9,206 C86.8,206 110.6,191.4 118.6,159.6"/>
  <path d="M6,170.2 L15.3,159.6 L27.2,166.3"/>
  <path d="M127.9,170.2 L118.6,159.6 L106.7,166.3"/>
  <path d="M77.5,16.6 C102.7,25.9 110.6,59 93.4,85.5 C78.8,108 86.8,131.8 104,138.5" opacity="0.45"/>
</svg>
```
