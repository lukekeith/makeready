/**
 * theme-backgrounds D15/D21: the six fixture Backgrounds. Each file is an owner image resized to fit
 * 1320×2868 (JPEG q85, D6). Title, alt text and tags are committed so a fixture reset never calls
 * the AI. `key` is the lower-cased file stem (D4), which orders the browse.
 */
export interface FixtureBackground {
  key: string
  /** The file's name inside this folder. */
  file: string
  title: string
  altText: string
  tags: string[]
}

export const FIXTURE_BACKGROUNDS: readonly FixtureBackground[] = [
  { key: '01-alpenglow', file: '01-alpenglow.jpg', title: 'Alpenglow', altText: 'A snow-covered mountain peak glowing orange at dusk above a bank of cloud under a deep blue sky', tags: ['mountain', 'alpenglow', 'snow', 'dusk', 'clouds'] },
  { key: '02-midnight-rift', file: '02-midnight-rift.jpg', title: 'Midnight Rift', altText: 'The Milky Way arching over a rocky ridge with a few pine trees under a dark purple night sky', tags: ['night', 'stars', 'milky way', 'ridge', 'trees'] },
  { key: '03-fern-falls', file: '03-fern-falls.jpg', title: 'Fern Falls', altText: 'A slender waterfall dropping into a green pool in a mossy forest, ferns in the foreground', tags: ['waterfall', 'forest', 'ferns', 'moss', 'green'] },
  { key: '04-afterglow', file: '04-afterglow.jpg', title: 'Afterglow', altText: 'A red and orange sunset glowing along the horizon above dark rippling ocean water under a purple sky', tags: ['sunset', 'ocean', 'sea', 'purple', 'horizon'] },
  { key: '05-boreal-light', file: '05-boreal-light.jpg', title: 'Boreal Light', altText: 'Green northern lights curling over still dark water and snowy mountains at night', tags: ['aurora', 'northern lights', 'night', 'mountains', 'water'] },
  { key: '06-copper-dunes', file: '06-copper-dunes.jpg', title: 'Copper Dunes', altText: 'Rippled copper-orange sand dunes curving in warm light and deep shadow', tags: ['desert', 'dunes', 'sand', 'copper', 'light'] },
]
