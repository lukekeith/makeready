/**
 * D38: how much shorter "In browser" is than full screen, per stage width, in points.
 *
 * Measured once on 2026-12-16 in the iOS simulator (iOS 26.5) in Mobile Safari, compact tab bar, portrait, loading a
 * page that printed `innerHeight` and `screen.height` and reading the two off a screenshot. The inset is
 * `screen.height - innerHeight`, the status bar plus the tab bar:
 *
 *   375 wide  iPhone 13 mini      screen 812, innerHeight 664  -> 148
 *   393 wide  iPhone 16           screen 852, innerHeight 695  -> 157
 *   440 wide  iPhone 16 Pro Max   screen 956, innerHeight 796  -> 160
 *
 * A width between two measured ones uses the nearest.
 */
const insets: ReadonlyArray<readonly [width: number, inset: number]> = [
  [375, 148],
  [393, 157],
  [440, 160],
]

export function browserInset(stageWidth: number): number {
  return insets.reduce((best, candidate) =>
    Math.abs(candidate[0] - stageWidth) < Math.abs(best[0] - stageWidth) ? candidate : best,
  )[1]
}
