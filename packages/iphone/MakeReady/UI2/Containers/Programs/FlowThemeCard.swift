//
//  FlowThemeCard.swift
//  bible-themes D5, D7 — one card of a Bible page's Themes sheet.
//
//  The page as that theme draws it: this page with the theme (or Blank slate) applied to a copy, drawn through the
//  same page views the player uses — the canvas, the theme's layers, the themed citation and C-092's verse styles —
//  at 440 × 956 wu and scaled to the card's width. The page itself is never touched.
//

import SwiftUI

struct FlowThemeCard: View {
    /// What one card draws. Built when the sheet opens and again when what it draws changes — never per read
    /// (cover-designs F11); the sheet only reads it.
    struct State {
        /// The page with the theme or Blank slate applied — a copy, never saved.
        let document: ActivityDocument
        let background: ActivityCanvas<AnyView>.Background
        /// nil = Blank slate, which draws no theme layers.
        let style: FlowThemeStyle?
        /// theme-artwork D14: the theme's default drawing — the card's copy carries none of the page's own drawings.
        var lineArt: [LineArtLayer.Item] = []
        /// member-preview D11: the catalogue the card was built from.
        var catalogue: DesignCatalogue = .builtIn
    }

    let state: State?

    var body: some View {
        GeometryReader { proxy in
            if let state {
                ActivityCanvas<AnyView>(
                    background: state.background,
                    mode: .viewer,
                    content: { AnyView(Self.page(of: state)) },
                    verticalAnchor: .top
                )
                .frame(width: Self.pageWidth, height: Self.pageHeight)
                .scaleEffect(proxy.size.width / Self.pageWidth, anchor: .topLeading)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .clipped()
                .allowsHitTesting(false)
            } else {
                ThemeCardSkeleton()
            }
        }
    }

    /// The theme's layers under the page's blocks at the stack's frames; a citation draws as the theme styles it, and the
    /// band's citation draws in the band alone (D4, D9).
    private static func page(of state: State) -> some View {
        let objects = ActivityThumbnail.objects(for: state.document, in: state.catalogue)
        let frames = BibleScripture.stackObjects(of: state.document).map(\.object)
        let citations = ActivityThumbnail.flowCitationPositions(of: state.document)
        let band = state.style?.citePlacement == .band ? citations.first : nil
        return ZStack(alignment: .topLeading) {
            if let style = state.style {
                FlowThemeLayers(style: style, pageHeight: pageHeight, content: style.panel == nil ? nil : contentRect(of: state.document),
                                bandCitation: band.map { frames[$0].text })
            }
            // theme-artwork D8, D14, F9: the drawings over the theme's layers and under the blocks, in content space.
            if !state.lineArt.isEmpty {
                LineArtLayer(items: state.lineArt)
                    .frame(width: pageWidth, height: pageHeight, alignment: .topLeading)
            }
            ForEach(Array(objects.enumerated()), id: \.offset) { position, object in
                Group {
                    if let style = state.style, citations.contains(position) {
                        if position == band {
                            Color.clear.frame(height: 1)
                        } else {
                            // §61.2 (D10): the block's stored font, size and colour.
                            FlowThemeCitation(text: frames[position].text, style: style, alignment: frames[position].alignment,
                                              font: object.font, size: object.size, color: object.color)
                        }
                    } else {
                        object
                    }
                }
                .frame(width: object.transform.width)
                .position(object.transform.position)
            }
        }
        .frame(width: pageWidth, alignment: .topLeading)
        .environment(\.flowThemeStyle, state.style)
    }

    /// The panel's content: the union of the drawn blocks' frames.
    private static func contentRect(of document: ActivityDocument) -> CGRect? {
        guard let flow = document.flow, let stack = BibleScripture.stack(of: document) else { return nil }
        let rects = zip(flow.blocks, stack.frames).filter { $0.0.kind != .spacer }
            .map { CGRect(x: $0.1.x, y: $0.1.y, width: $0.1.width, height: $0.1.height) }
        guard let first = rects.first else { return nil }
        return rects.dropFirst().reduce(first) { $0.union($1) }
    }

    private static let pageWidth: CGFloat = 440
    private static let pageHeight: CGFloat = 956

    // MARK: - Building a card

    /// `page` drawn with `theme` (nil = Blank slate). `stock` gives a photo theme its starter when it has loaded;
    /// `media` resolves the copy's image to its url.
    @MainActor
    static func state(_ theme: BibleTheme?, page: ActivityDocument, stock: [StockPhoto],
                      media: [String: MediaMapEntry], catalogue: DesignCatalogue? = nil) -> State {
        // nil = the served catalogue, resolved here on the main actor (a default argument is evaluated nonisolated).
        let catalogue = catalogue ?? AppState.shared.designCatalogue
        let applied = theme ?? BibleTheme.named("blank", in: catalogue)
        let copy = cardPage(page)
        let document = applied.map { BibleTheming.apply($0, to: copy, stock: stock, in: catalogue) } ?? copy
        return State(document: document, background: ActivityViewerMapper.coverBackground(document.background, media: media),
                     style: ActivitiesEditorMapper.flowTheme(for: document, in: catalogue),
                     lineArt: LineArtMapper.items(for: document, in: catalogue), catalogue: catalogue)
    }

    /// theme-artwork D14: the page a card draws from — a copy without `content.lineArt`, so the card shows the theme's
    /// default drawing and none of the page's own.
    static func cardPage(_ page: ActivityDocument) -> ActivityDocument {
        var copy = page
        copy.lineArt = nil
        return copy
    }
}
