//
//  TextThemeCard.swift
//  text-themes D3, D14, D18 — one card of a text page's Themes sheet.
//
//  The page as that theme draws it: this page's text with the theme (or Blank slate) applied to a copy, drawn as the
//  player draws a canvas page at 440 × 956 wu and scaled to the card's width. The page itself is never touched.
//

import SwiftUI

struct TextThemeCard: View {
    /// What one card draws. Built when the sheet opens and again when what it draws changes — never per read
    /// (cover-designs F11); the sheet only reads it.
    struct State {
        /// The page with the theme or Blank slate applied — a copy, never saved.
        let document: ActivityDocument
        let background: ActivityCanvas<AnyView>.Background
        /// The theme drawn; nil = Blank slate, which draws no decorations.
        let themeId: String?
        let tier: TextTheme.Tier
        let verticalAnchor: ActivityCanvas<AnyView>.VerticalAnchor
        let contentExtent: ClosedRange<CGFloat>?
        /// theme-artwork D14: the theme's default drawing — the card's copy carries none of the page's own drawings.
        var lineArt: [LineArtLayer.Item] = []
        /// member-preview D11: the catalogue `themeId` is read from — the one the card was built from.
        var catalogue: DesignCatalogue
    }

    let state: State?

    var body: some View {
        GeometryReader { proxy in
            if let state {
                ActivityCanvas<AnyView>(
                    background: state.background,
                    mode: .viewer,
                    content: { AnyView(Self.objects(of: state.document, in: state.catalogue)) },
                    verticalAnchor: state.verticalAnchor,
                    contentExtent: state.contentExtent,
                    textTheme: state.themeId.map { ($0, state.tier) },
                    catalogue: state.catalogue,
                    lineArt: state.lineArt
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

    /// The page's text objects at their transforms, as the player places them (C-092 never offsets itself).
    private static func objects(of document: ActivityDocument, in catalogue: DesignCatalogue) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(ActivityThumbnail.objects(for: document, in: catalogue).enumerated()), id: \.offset) { _, object in
                object
                    .frame(width: object.transform.width)
                    .position(object.transform.position)
            }
        }
        .frame(width: pageWidth, alignment: .topLeading)
    }

    private static let pageWidth: CGFloat = 440
    private static let pageHeight: CGFloat = 956

    // MARK: - Building a card

    /// D3, D18: `page` drawn with `theme` (nil = Blank slate). `stock` gives a photo theme its starter when it has loaded
    /// (D14); `media` resolves the copy's image to its url.
    @MainActor
    static func state(_ theme: TextTheme?, page: ActivityDocument, stock: [StockPhoto],
                      media: [String: MediaMapEntry], catalogue: DesignCatalogue? = nil) -> State {
        // nil = the served catalogue, resolved here on the main actor (a default argument is evaluated nonisolated).
        let catalogue = catalogue ?? AppState.shared.designCatalogue
        let copy = cardPage(page)
        let document = theme.map { TextThemeDocument.apply($0, to: copy, stock: stock, in: catalogue) } ?? TextThemeDocument.blankSlate(copy, in: catalogue)
        let tier = theme.map {
            TextThemeEngine.resolve(theme: $0, texts: document.textObjects.map(\.text), overrides: [], current: []).tier
        } ?? .short
        let anchor: ActivityCanvas<AnyView>.VerticalAnchor =
            document.raw[path: ["content", "verticalAnchor"]] == .string("top") ? .top : .center
        return State(document: document, background: ActivityViewerMapper.coverBackground(document.background, media: media),
                     themeId: theme?.id, tier: tier, verticalAnchor: anchor,
                     contentExtent: ActivityViewerMapper.objectExtent(of: document, in: catalogue),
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
