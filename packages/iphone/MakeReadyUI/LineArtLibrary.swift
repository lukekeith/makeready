//
//  LineArtLibrary.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-173-coverpage in d2m (§4 `LineArtLibrary`; theme-artwork D6, D7). Shared with the
//  text and Bible themes; not a registry row.
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI
import UIKit

/// C-173 §4 `LineArtLibrary` — the bundled line-art drawings (line-art-editing D13, D14;
/// theme-artwork D6): copies of the library entries of `server/data/line-art.json` (on main:
/// `docs/features/lesson-themes/line-art.json`) whose `id` is the key, so a cover or theme whose
/// stored document leaves `lineArt` absent still draws what released builds draw. Readable from
/// the app target. FLAGGED LITERALS — every path, stroke opacity and fill is the library's,
/// verbatim.
enum LineArtLibrary {
    struct Drawing {
        let name: String
        let w: Double
        let h: Double
        let strokes: [LineArtLayer.Stroke]
    }

    static let drawings: [String: Drawing] = [
        "mountain": Drawing(name: "Mountain", w: 212, h: 116.3, strokes: [
            .init(d: "M11.8,110.3 L66.3,45.4 L88.3,65.1 L118.5,6 L157.9,76.7 L200.2,110.3"),
            .init(d: "M108,25.7 L118.5,6 L130.1,28"),
            .init(d: "M6,110.3 L206,110.3", opacity: 0.5)
        ]),
        "waves": Drawing(name: "Waves", w: 212, h: 51.7, strokes: [
            .init(d: "M6,10.6 Q30.9,1.4 55.9,10.6 T105.7,10.6 T155.6,10.6 T206,10.6"),
            .init(d: "M6,25.8 Q30.9,16.7 55.9,25.8 T105.7,25.8 T155.6,25.8 T206,25.8", opacity: 0.7),
            .init(d: "M6,41.1 Q30.9,32 55.9,41.1 T105.7,41.1 T155.6,41.1 T206,41.1", opacity: 0.45)
        ]),
        "trail": Drawing(name: "Trail", w: 62.7, h: 212, strokes: [
            .init(d: "M56.7,206 C35.7,178 64.4,157 45.5,126.1 C28.7,97.4 -4.2,107.9 9.1,70.1 C18.2,44.9 30.8,33 22.4,14.1", dash: [0.7, 3.2]),
            .init(d: "M24.9,9.2 A3.2,3.2 0 1 0 18.6,9.2 A3.2,3.2 0 1 0 24.9,9.2 Z")
        ]),
        "doorway": Drawing(name: "Doorway", w: 126.3, h: 212, strokes: [
            .init(d: "M19.7,198 L19.7,49.4 A43.4,43.4 0 0 1 106.6,49.4 L106.6,198"),
            .init(d: "M30,198 L30,52.8 A33.1,33.1 0 0 1 96.3,52.8 L96.3,198", opacity: 0.45),
            .init(d: "M6,198 L120.3,198"),
            .init(d: "M15.1,206 L111.2,206", opacity: 0.5)
        ]),
        "vine": Drawing(name: "Vine", w: 40.6, h: 212, strokes: [
            .init(d: "M17.3,206 C7.8,167.9 30,142.5 18,104.4 C8.4,72.7 28.1,47.3 20.5,6"),
            .init(d: "M16.8,158.3 A5.1,2.2 -40 1 0 9,164.8 A5.1,2.2 -40 1 0 16.8,158.3 Z"),
            .init(d: "M32.3,135.9 A5.1,2.2 35 1 0 24,130.1 A5.1,2.2 35 1 0 32.3,135.9 Z"),
            .init(d: "M14.5,85.6 A5.1,2.2 -35 1 0 6.2,91.5 A5.1,2.2 -35 1 0 14.5,85.6 Z"),
            .init(d: "M34.4,62.5 A5.1,2.2 30 1 0 25.6,57.4 A5.1,2.2 30 1 0 34.4,62.5 Z"),
            .init(d: "M20.5,20 A5.1,2.2 -30 1 0 11.7,25 A5.1,2.2 -30 1 0 20.5,20 Z")
        ]),
        "star": Drawing(name: "Star", w: 212, h: 212, strokes: [
            .init(d: "M102.4,40 L108.8,95.3 L164,101.7 L108.8,108.1 L102.4,163.3 L96,108.1 L40.7,101.7 L96,95.3 Z"),
            .init(d: "M102.4,6 L102.4,27.3", opacity: 0.6),
            .init(d: "M102.4,176.1 L102.4,197.4", opacity: 0.6),
            .init(d: "M6,101.7 L27.3,101.7", opacity: 0.6),
            .init(d: "M177.5,101.7 L198.8,101.7", opacity: 0.6),
            .init(d: "M14.6,27.3 A1.6,1.6 0 1 0 11.5,27.3 A1.6,1.6 0 1 0 14.6,27.3 Z", fill: true),
            .init(d: "M191.8,20.2 A1.6,1.6 0 1 0 188.7,20.2 A1.6,1.6 0 1 0 191.8,20.2 Z", fill: true),
            .init(d: "M177.7,204.4 A1.6,1.6 0 1 0 174.5,204.4 A1.6,1.6 0 1 0 177.7,204.4 Z", fill: true),
            .init(d: "M28.8,190.3 A1.6,1.6 0 1 0 25.7,190.3 A1.6,1.6 0 1 0 28.8,190.3 Z", fill: true),
            .init(d: "M206,133.6 A1.6,1.6 0 1 0 202.9,133.6 A1.6,1.6 0 1 0 206,133.6 Z", fill: true)
        ]),
        "ring": Drawing(name: "Ring", w: 212, h: 212, strokes: [
            .init(d: "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z")
        ]),
        "rings": Drawing(name: "Rings", w: 212, h: 212, strokes: [
            .init(d: "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z"),
            .init(d: "M191.5,106 A85.5,85.5 0 1 0 20.5,106 A85.5,85.5 0 1 0 191.5,106 Z", opacity: 0.5)
        ]),
        "horizon": Drawing(name: "Horizon", w: 212, h: 144.2, strokes: [
            .init(d: "M172.1,72.1 A66.1,66.1 0 1 0 39.9,72.1 A66.1,66.1 0 1 0 172.1,72.1 Z"),
            .init(d: "M6,88.5 L206,88.5")
        ]),
        "quote": Drawing(name: "Quote mark", w: 212, h: 158.5, strokes: [
            .init(d: "M54.8,152.5 Q42.2,152.5 32.8,147.5 Q23.3,142.5 17.5,134.1 Q12.3,125.7 9.1,114.1 Q6,102.6 6,90 Q6,64.3 19.4,41.7 Q32.8,19.1 61.1,6 L65.8,15.4 Q51.1,22.3 39.9,35.1 Q28.6,48 26.5,62.2 Q23.3,73.2 25.9,83.7 Q37.5,71.1 56.9,71.1 Q74.8,71.1 86.3,81.9 Q97.9,92.6 97.9,111.5 Q97.9,129.9 85.8,141.2 Q73.7,152.5 54.8,152.5 Z", fill: true),
            .init(d: "M163,152.5 Q150.4,152.5 140.9,147.5 Q131.5,142.5 125.7,134.1 Q120.4,125.7 117.3,114.1 Q114.1,102.6 114.1,90 Q114.1,64.3 127.5,41.7 Q140.9,19.1 169.3,6 L174,15.4 Q159.3,22.3 148,35.1 Q136.7,48 134.6,62.2 Q131.5,73.2 134.1,83.7 Q145.6,71.1 165.1,71.1 Q182.9,71.1 194.5,81.9 Q206,92.6 206,111.5 Q206,129.9 193.9,141.2 Q181.9,152.5 163,152.5 Z", fill: true)
        ]),
        "plaincross": Drawing(name: "Plain cross", w: 212, h: 212, strokes: [
            .init(d: "M106,6 L106,206"),
            .init(d: "M41,69 L171,69")
        ]),
        // lesson-theme-picker D21, D33: the eleven drawings of the ten added covers.
        "chalice": Drawing(name: "Chalice", w: 118.7, h: 212, strokes: [
            .init(d: "M112.7,15.5 A53.3,9.5 0 1 0 6,15.5 A53.3,9.5 0 1 0 112.7,15.5 Z"),
            .init(d: "M6,15.5 C6,84.1 32.7,114.6 59.3,114.6 C86,114.6 112.7,84.1 112.7,15.5"),
            .init(d: "M59.3,114.6 L59.3,177.4"),
            .init(d: "M67.9,147 A8.6,5.7 0 1 0 50.8,147 A8.6,5.7 0 1 0 67.9,147 Z"),
            .init(d: "M25,206 C34.6,188.9 49.8,179.3 59.3,177.4 C68.9,179.3 84.1,188.9 93.6,206"),
            .init(d: "M15.5,206 L103.1,206"),
            .init(d: "M15.5,44.1 C25,72.7 38.4,89.8 53.6,99.3", opacity: 0.4)
        ]),
        "wheat": Drawing(name: "Wheat", w: 80.8, h: 212, strokes: [
            .init(d: "M42.3,206 L9.8,35.4"),
            .init(d: "M24.4,91.8 A4.4,1.3 -74.8 1 0 22.2,100.2 A4.4,1.3 -74.8 1 0 24.4,91.8 Z"),
            .init(d: "M16.9,93.2 A4.4,1.3 -126.8 1 0 22.2,100.2 A4.4,1.3 -126.8 1 0 16.9,93.2 Z"),
            .init(d: "M22.7,82.4 A4.4,1.3 -74.8 1 0 20.4,90.8 A4.4,1.3 -74.8 1 0 22.7,82.4 Z"),
            .init(d: "M15.2,83.8 A4.4,1.3 -126.8 1 0 20.4,90.8 A4.4,1.3 -126.8 1 0 15.2,83.8 Z"),
            .init(d: "M20.9,73 A4.4,1.3 -74.8 1 0 18.6,81.4 A4.4,1.3 -74.8 1 0 20.9,73 Z"),
            .init(d: "M13.4,74.5 A4.4,1.3 -126.8 1 0 18.6,81.4 A4.4,1.3 -126.8 1 0 13.4,74.5 Z"),
            .init(d: "M19.1,63.6 A4.4,1.3 -74.8 1 0 16.8,72 A4.4,1.3 -74.8 1 0 19.1,63.6 Z"),
            .init(d: "M11.6,65 A4.4,1.3 -126.8 1 0 16.8,72 A4.4,1.3 -126.8 1 0 11.6,65 Z"),
            .init(d: "M17.3,54.3 A4.4,1.3 -74.8 1 0 15,62.7 A4.4,1.3 -74.8 1 0 17.3,54.3 Z"),
            .init(d: "M9.8,55.7 A4.4,1.3 -126.8 1 0 15,62.7 A4.4,1.3 -126.8 1 0 9.8,55.7 Z"),
            .init(d: "M15.5,44.8 A4.4,1.3 -74.8 1 0 13.2,53.3 A4.4,1.3 -74.8 1 0 15.5,44.8 Z"),
            .init(d: "M8,46.3 A4.4,1.3 -126.8 1 0 13.2,53.3 A4.4,1.3 -126.8 1 0 8,46.3 Z"),
            .init(d: "M13.7,35.5 A4.4,1.3 -74.8 1 0 11.4,43.9 A4.4,1.3 -74.8 1 0 13.7,35.5 Z"),
            .init(d: "M6.2,36.9 A4.4,1.3 -126.8 1 0 11.4,43.9 A4.4,1.3 -126.8 1 0 6.2,36.9 Z"),
            .init(d: "M9.8,35.4 L7.3,22.1", opacity: 0.6),
            .init(d: "M42.3,206 L40,19.5"),
            .init(d: "M44.6,82.5 A4.4,1.3 -64.7 1 0 40.9,90.4 A4.4,1.3 -64.7 1 0 44.6,82.5 Z"),
            .init(d: "M36.9,82.6 A4.4,1.3 -116.7 1 0 40.9,90.4 A4.4,1.3 -116.7 1 0 36.9,82.6 Z"),
            .init(d: "M44.4,72.2 A4.4,1.3 -64.7 1 0 40.7,80.1 A4.4,1.3 -64.7 1 0 44.4,72.2 Z"),
            .init(d: "M36.8,72.3 A4.4,1.3 -116.7 1 0 40.7,80.1 A4.4,1.3 -116.7 1 0 36.8,72.3 Z"),
            .init(d: "M44.3,62 A4.4,1.3 -64.7 1 0 40.6,69.8 A4.4,1.3 -64.7 1 0 44.3,62 Z"),
            .init(d: "M36.7,62.1 A4.4,1.3 -116.7 1 0 40.6,69.8 A4.4,1.3 -116.7 1 0 36.7,62.1 Z"),
            .init(d: "M44.2,51.7 A4.4,1.3 -64.7 1 0 40.5,59.6 A4.4,1.3 -64.7 1 0 44.2,51.7 Z"),
            .init(d: "M36.5,51.8 A4.4,1.3 -116.7 1 0 40.5,59.6 A4.4,1.3 -116.7 1 0 36.5,51.8 Z"),
            .init(d: "M44.1,41.4 A4.4,1.3 -64.7 1 0 40.4,49.3 A4.4,1.3 -64.7 1 0 44.1,41.4 Z"),
            .init(d: "M36.4,41.6 A4.4,1.3 -116.7 1 0 40.4,49.3 A4.4,1.3 -116.7 1 0 36.4,41.6 Z"),
            .init(d: "M43.9,31.2 A4.4,1.3 -64.7 1 0 40.2,39.1 A4.4,1.3 -64.7 1 0 43.9,31.2 Z"),
            .init(d: "M36.3,31.3 A4.4,1.3 -116.7 1 0 40.2,39.1 A4.4,1.3 -116.7 1 0 36.3,31.3 Z"),
            .init(d: "M43.8,20.9 A4.4,1.3 -64.7 1 0 40.1,28.8 A4.4,1.3 -64.7 1 0 43.8,20.9 Z"),
            .init(d: "M36.1,21 A4.4,1.3 -116.7 1 0 40.1,28.8 A4.4,1.3 -116.7 1 0 36.1,21 Z"),
            .init(d: "M40,19.5 L39.8,6", opacity: 0.6),
            .init(d: "M42.3,206 L70.9,40.1"),
            .init(d: "M65.2,96.1 A4.4,1.3 -54.2 1 0 60,103.1 A4.4,1.3 -54.2 1 0 65.2,96.1 Z"),
            .init(d: "M57.6,94.8 A4.4,1.3 -106.2 1 0 60,103.1 A4.4,1.3 -106.2 1 0 57.6,94.8 Z"),
            .init(d: "M66.7,87 A4.4,1.3 -54.2 1 0 61.6,94 A4.4,1.3 -54.2 1 0 66.7,87 Z"),
            .init(d: "M59.2,85.6 A4.4,1.3 -106.2 1 0 61.6,94 A4.4,1.3 -106.2 1 0 59.2,85.6 Z"),
            .init(d: "M68.3,77.8 A4.4,1.3 -54.2 1 0 63.2,84.9 A4.4,1.3 -54.2 1 0 68.3,77.8 Z"),
            .init(d: "M60.7,76.5 A4.4,1.3 -106.2 1 0 63.2,84.9 A4.4,1.3 -106.2 1 0 60.7,76.5 Z"),
            .init(d: "M69.9,68.7 A4.4,1.3 -54.2 1 0 64.8,75.8 A4.4,1.3 -54.2 1 0 69.9,68.7 Z"),
            .init(d: "M62.3,67.4 A4.4,1.3 -106.2 1 0 64.8,75.8 A4.4,1.3 -106.2 1 0 62.3,67.4 Z"),
            .init(d: "M71.4,59.6 A4.4,1.3 -54.2 1 0 66.3,66.7 A4.4,1.3 -54.2 1 0 71.4,59.6 Z"),
            .init(d: "M63.9,58.3 A4.4,1.3 -106.2 1 0 66.3,66.7 A4.4,1.3 -106.2 1 0 63.9,58.3 Z"),
            .init(d: "M73,50.4 A4.4,1.3 -54.2 1 0 67.9,57.5 A4.4,1.3 -54.2 1 0 73,50.4 Z"),
            .init(d: "M65.5,49.2 A4.4,1.3 -106.2 1 0 67.9,57.5 A4.4,1.3 -106.2 1 0 65.5,49.2 Z"),
            .init(d: "M74.6,41.4 A4.4,1.3 -54.2 1 0 69.5,48.4 A4.4,1.3 -54.2 1 0 74.6,41.4 Z"),
            .init(d: "M67.1,40 A4.4,1.3 -106.2 1 0 69.5,48.4 A4.4,1.3 -106.2 1 0 67.1,40 Z"),
            .init(d: "M70.9,40.1 L73.2,26.8", opacity: 0.6)
        ]),
        "spring": Drawing(name: "Spring", w: 212, h: 187.4, strokes: [
            .init(d: "M66.3,6 L145.7,6"),
            .init(d: "M87,7.6 L87,148.9"),
            .init(d: "M96.5,7.6 L96.5,148.9", opacity: 0.6),
            .init(d: "M106,7.6 L106,148.9"),
            .init(d: "M115.5,7.6 L115.5,148.9", opacity: 0.6),
            .init(d: "M125,7.6 L125,148.9"),
            .init(d: "M137.7,161.6 A31.7,6.3 0 1 0 74.3,161.6 A31.7,6.3 0 1 0 137.7,161.6 Z"),
            .init(d: "M171.1,161.6 A65.1,12.7 0 1 0 40.9,161.6 A65.1,12.7 0 1 0 171.1,161.6 Z", opacity: 0.6),
            .init(d: "M206,161.6 A100,19.8 0 1 0 6,161.6 A100,19.8 0 1 0 206,161.6 Z", opacity: 0.3)
        ]),
        "lighthouse": Drawing(name: "Lighthouse", w: 207, h: 212, strokes: [
            .init(d: "M83.1,187 L89.8,58.5 L116.6,58.5 L123.3,187"),
            .init(d: "M87.5,103.2 L119,103.2"),
            .init(d: "M85.4,142.3 L121,142.3"),
            .init(d: "M84.2,58.5 L122.2,58.5"),
            .init(d: "M93.2,28.3 L113.3,28.3 L113.3,58.5 L93.2,58.5 Z"),
            .init(d: "M103.2,28.3 L103.2,58.5", opacity: 0.5),
            .init(d: "M89.8,28.3 L103.2,13.8 L116.6,28.3"),
            .init(d: "M103.2,13.8 L103.2,6"),
            .init(d: "M93.2,37.3 L6,11.6 M93.2,49.6 L6,76.4 M113.3,37.3 L201,11.6 M113.3,49.6 L201,76.4", opacity: 0.4),
            .init(d: "M59.6,188.1 Q103.2,179.2 146.8,188.1"),
            .init(d: "M16.1,202.6 Q37.3,195.9 58.5,202.6 T101,202.6 T143.4,202.6 T185.9,202.6", opacity: 0.55)
        ]),
        "crook": Drawing(name: "Shepherd's crook", w: 43.3, h: 212, strokes: [
            .init(d: "M37.3,206 L37.3,26.8 C37.3,-0.2 6,-0.2 6,22.6 C6,32.8 13.6,36.1 18.7,31.9")
        ]),
        "hills": Drawing(name: "Hills", w: 212, h: 27.3, strokes: [
            .init(d: "M6,21.3 Q67.1,2.9 118,11.1 T206,6", opacity: 0.5)
        ]),
        "anchor": Drawing(name: "Anchor", w: 133.9, h: 212, strokes: [
            .init(d: "M77.5,16.6 A10.6,10.6 0 1 0 56.3,16.6 A10.6,10.6 0 1 0 77.5,16.6 Z"),
            .init(d: "M66.9,27.2 L66.9,206"),
            .init(d: "M36.5,52.4 L97.4,52.4"),
            .init(d: "M36.5,52.4 A2.6,2.6 0 1 0 31.2,52.4 A2.6,2.6 0 1 0 36.5,52.4 Z"),
            .init(d: "M102.7,52.4 A2.6,2.6 0 1 0 97.4,52.4 A2.6,2.6 0 1 0 102.7,52.4 Z"),
            .init(d: "M15.3,159.6 C23.2,191.4 47.1,206 66.9,206 C86.8,206 110.6,191.4 118.6,159.6"),
            .init(d: "M6,170.2 L15.3,159.6 L27.2,166.3"),
            .init(d: "M127.9,170.2 L118.6,159.6 L106.7,166.3"),
            .init(d: "M77.5,16.6 C102.7,25.9 110.6,59 93.4,85.5 C78.8,108 86.8,131.8 104,138.5", opacity: 0.45)
        ]),
        "oillamp": Drawing(name: "Oil lamp", w: 212, h: 134.5, strokes: [
            .init(d: "M187.3,53.6 A28.8,28.8 0 1 0 129.6,53.6 A28.8,28.8 0 1 0 187.3,53.6 Z", opacity: 0.25),
            .init(d: "M206,53.6 A47.6,47.6 0 1 0 110.9,53.6 A47.6,47.6 0 1 0 206,53.6 Z", opacity: 0.12),
            .init(d: "M22.9,88.2 C25.8,111.2 51.8,118.4 77.7,118.4 C99.3,118.4 116.6,109.8 123.8,95.4 L155.5,76.6 L152.7,83.8 C144,93.9 129.6,98.3 116.6,102.6"),
            .init(d: "M20.1,88.2 L125.3,88.2"),
            .init(d: "M37.4,88.2 C43.1,69.4 96.5,69.4 106.5,88.2"),
            .init(d: "M75.5,67.3 A3.6,3.6 0 1 0 68.3,67.3 A3.6,3.6 0 1 0 75.5,67.3 Z"),
            .init(d: "M22.9,91 C1.3,86.7 -1.6,111.2 25.8,106.9"),
            .init(d: "M61.9,118.4 L57.5,128.5 L99.3,128.5 L95,118.4"),
            .init(d: "M157,73.7 C148.3,60.8 152.7,43.5 159.9,31.9 C167.1,46.4 170,60.8 157,73.7 Z"),
            .init(d: "M157.7,69.4 C154.1,62.2 155.5,53.6 159.9,46.4 C163.5,55 164.2,62.2 157.7,69.4 Z", opacity: 0.6)
        ]),
        "cairn": Drawing(name: "Cairn", w: 212, h: 149.5, strokes: [
            .init(d: "M160.9,126.2 A55.3,17.4 0 1 0 50.3,126.2 A55.3,17.4 0 1 0 160.9,126.2 Z"),
            .init(d: "M143.5,90 A42.7,15.8 -4 1 0 58.3,96 A42.7,15.8 -4 1 0 143.5,90 Z"),
            .init(d: "M141.8,65.8 A33.2,14.2 5 1 0 75.7,60 A33.2,14.2 5 1 0 141.8,65.8 Z"),
            .init(d: "M127.6,34.4 A23.7,11.9 -6 1 0 80.5,39.3 A23.7,11.9 -6 1 0 127.6,34.4 Z"),
            .init(d: "M121.4,15.5 A14.2,9.5 0 1 0 93,15.5 A14.2,9.5 0 1 0 121.4,15.5 Z"),
            .init(d: "M6,143.5 L206,143.5", opacity: 0.5)
        ]),
        "dove": Drawing(name: "Dove", w: 169.7, h: 212, strokes: [
            .init(d: "M85.7,6 L85.7,69.8 M53.1,13.1 L71.5,72.7 M118.3,13.1 L99.9,72.7", opacity: 0.3),
            .init(d: "M24.7,177.6 L34.6,173.4 C38.9,164.9 50.2,162 58.8,167.7 C72.9,177.6 98.5,181.9 124,174.8 L159.5,159.2 L153.8,176.2 L163.7,184.7 L132.5,189 C107,201.7 67.3,203.2 46,190.4 C38.9,186.1 34.6,181.9 34.6,177.6"),
            .init(d: "M68.7,176.2 C75.8,140.8 99.9,113.8 138.2,102.5 C128.3,125.1 122.6,150.7 105.6,179"),
            .init(d: "M81.5,177.6 C81.5,153.5 91.4,135.1 107,125.1", opacity: 0.5),
            .init(d: "M47.4,172.7 A1.4,1.4 0 1 0 44.6,172.7 A1.4,1.4 0 1 0 47.4,172.7 Z", fill: true),
            .init(d: "M27.6,177.6 C20.5,186.1 14.8,194.7 9.1,206"),
            .init(d: "M26,188.6 A6.4,2.5 -30 1 0 14.9,195 A6.4,2.5 -30 1 0 26,188.6 Z"),
            .init(d: "M14.6,196.7 A6.4,2.5 50 1 0 6.4,186.9 A6.4,2.5 50 1 0 14.6,196.7 Z")
        ]),
        "rainbow": Drawing(name: "Rainbow", w: 212, h: 99, strokes: [
            .init(d: "M18.8,93 A87,87 0 0 1 192.7,93"),
            .init(d: "M30.3,93 A75.4,75.4 0 0 1 181.1,93", tone: 2),
            .init(d: "M41.9,93 A63.8,63.8 0 0 1 169.5,93", tone: 3),
            .init(d: "M6,93 L206,93", tone: 2, opacity: 0.5)
        ])
    ]

    /// §4: the bundled drawing `key` as an item — `id` = the key, `rotation` 0, its box centred at
    /// `centre` and `width` wide (both wu), in `color` (`#RRGGBB`), `tones` the colours of tones 2
    /// and 3 (a drawing with toned strokes, `rainbow`). A non-nil `strokeOpacity` is
    /// set on every stroke of the copy; nil leaves the library's. Nil for an unknown key.
    static func item(key: String, centre: CGPoint, width: CGFloat, color: String,
                     tones: [String] = [], strokeOpacity: Double? = nil) -> LineArtLayer.Item? {
        guard let drawing = drawings[key] else { return nil }
        var strokes = drawing.strokes
        if let strokeOpacity {
            strokes = strokes.map { stroke in
                var copy = stroke
                copy.opacity = strokeOpacity
                return copy
            }
        }
        return LineArtLayer.Item(
            id: key, name: drawing.name, w: drawing.w, h: drawing.h, strokes: strokes,
            color: color, tones: tones, center: centre, width: width, rotation: 0)
    }

    /// §4: in wu, the box that lays the `quote` drawing exactly over the ink of U+201C set in the
    /// classic face at Bold, size `wu(200)`, when that text's top-left corner is at (`wu(18)`,
    /// `textTop`) — the baseline sits one ascender below the top. The drawing is that glyph's
    /// outline normalised so its longer side is 200 units inside a 6-unit margin, so the ink's
    /// longer side maps to 200 library units and the box's origin is the ink's origin less 6 units.
    /// FLAGGED LITERALS — 18 and 200 are the theme proof's quote placement and size (393 wide);
    /// 200 and 6 are the library's normalisation.
    static func quoteBox(textTop: CGFloat) -> (centre: CGPoint, width: CGFloat) {
        let size = wu(200)
        let font = CanvasTextObject.Font.classic.uiFont(weight: .bold, size: size) as CTFont
        var character: UniChar = 0x201C
        var glyph = CGGlyph()
        guard CTFontGetGlyphsForCharacters(font, &character, &glyph, 1),
              let drawing = drawings["quote"] else {
            return (CGPoint(x: wu(18) + size / 2, y: textTop + size / 2), size)
        }
        // Baseline origin, y up.
        let ink = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, nil, 1)
        let ascender = CTFontGetAscent(font)
        let scale = max(ink.width, ink.height) / 200            // wu per library unit
        let width = CGFloat(drawing.w) * scale
        let height = CGFloat(drawing.h) * scale
        let left = wu(18) + ink.minX - 6 * scale
        let top = textTop + ascender - ink.maxY - 6 * scale
        return (CGPoint(x: left + width / 2, y: top + height / 2), width)
    }

    /// A proof value (393 wide) in wu (440 wide).
    private static func wu(_ proof: CGFloat) -> CGFloat { proof * 440 / 393 }
}
