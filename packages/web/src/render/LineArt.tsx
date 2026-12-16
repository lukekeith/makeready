/** Line weight in wu (the iPhone's 2 x 440/393), stroked after the drawing is scaled. */
const LINE_WEIGHT = 2.2392

export interface LineArtStroke {
  d: string
  tone?: 1 | 2 | 3
  opacity?: number
  dash?: number[]
  fill?: boolean
}

/** One placed drawing, in the catalogue's flat shape: `x`, `y` are the box's centre and `width` its width, in wu (440 wide). */
export interface LineArtDrawing {
  w: number
  h: number
  strokes: LineArtStroke[]
  color: string
  tones?: string[]
  x: number
  y: number
  width: number
  rotation: number
}

/** A drawing as a page document stores it (`transform` nested) as the flat shape `<LineArt>` draws. */
export function drawingFromEntry(entry: {
  w: number
  h: number
  strokes: LineArtStroke[]
  color: string
  tones?: string[]
  transform: { x: number; y: number; width: number; rotation: number }
}): LineArtDrawing {
  const { transform, ...rest } = entry
  return { ...rest, ...transform }
}

/** Tone 1 is `color`; tone 2 and 3 are `tones[0]` and `tones[1]`, and a tone with no entry is `color`. */
const toneColor = (drawing: LineArtDrawing, tone: number | undefined) => drawing.tones?.[(tone ?? 1) - 2] ?? drawing.color

/**
 * Draws one embedded drawing inside a 440-wide page of wu: absolutely placed by its centre, rotated about it, its
 * strokes in array order. Round caps and joins, dashes scale with the drawing, a `fill` stroke is filled and not stroked.
 */
export function LineArt({ drawing }: { drawing: LineArtDrawing }) {
  if (!(drawing.w > 0 && drawing.h > 0 && drawing.width > 0)) return null
  const height = (drawing.width * drawing.h) / drawing.w
  const scale = drawing.width / drawing.w
  return (
    <svg
      data-testid="line-art"
      aria-hidden="true"
      viewBox={`0 0 ${drawing.w} ${drawing.h}`}
      style={{
        position: 'absolute',
        left: drawing.x - drawing.width / 2,
        top: drawing.y - height / 2,
        width: drawing.width,
        height,
        overflow: 'visible',
        transform: `rotate(${drawing.rotation}deg)`,
        pointerEvents: 'none',
      }}
    >
      {drawing.strokes.map((stroke, i) =>
        stroke.fill ? (
          <path key={i} d={stroke.d} fill={toneColor(drawing, stroke.tone)} fillOpacity={stroke.opacity ?? 1} />
        ) : (
          <path
            key={i}
            d={stroke.d}
            fill="none"
            stroke={toneColor(drawing, stroke.tone)}
            strokeOpacity={stroke.opacity ?? 1}
            strokeWidth={LINE_WEIGHT / scale}
            strokeLinecap="round"
            strokeLinejoin="round"
            strokeDasharray={stroke.dash && stroke.dash.every((n) => n > 0) ? stroke.dash.join(' ') : undefined}
          />
        ),
      )}
    </svg>
  )
}
