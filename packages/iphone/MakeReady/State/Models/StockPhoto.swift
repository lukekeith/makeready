import Foundation

/// cover-designs D11: one of the licensed starter photos in the MakeReady media library, as
/// `GET /api/media/stock` returns it. `id` is the stock id a cover design names.
struct StockPhoto: Codable, Hashable, Identifiable {
    let id: String
    let mediaId: String
    let url: String
    let thumbnailUrl: String?
    let width: Int?
    let height: Int?
}

/// The response of `GET /api/media/stock`.
struct StockPhotosResponse: Decodable {
    let success: Bool
    let stock: [StockPhoto]?
    let error: String?
}
