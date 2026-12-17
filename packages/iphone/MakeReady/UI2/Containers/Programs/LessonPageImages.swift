import Foundation

/// lesson-sort D20: the lesson preview overlay draws its pages from 220 pt renders (`ActivityThumbnail.pageWidth`),
/// about 4 MB each, and `Ui2ImageCache` never evicts. So only the pages of the last `show` stay cached; a page that
/// finishes drawing after the window moved or closed is removed at once. Rail images are never touched.
@MainActor
final class LessonPageImages {
    typealias Seed = (ActivitySummary) async -> Bool
    /// The title and day of the lesson an activity is in, for a cover's key and drawing (lesson-cover D20).
    typealias Context = (ActivitySummary) -> (title: String?, day: Int?)

    private var wanted: Set<URL> = []
    private var held: Set<URL> = []
    private let cache: Ui2ImageCache

    /// nil = the shared cache, resolved here on the main actor.
    init(cache: Ui2ImageCache? = nil) {
        self.cache = cache ?? .shared
    }

    /// Draws `activities`, in the order given, and keeps only their pages. `seed` draws one and says whether it
    /// landed; the default is the 220 pt render. `onLanded` runs after each page that landed and is still wanted.
    func show(_ activities: [ActivitySummary], media: [String: MediaMapEntry], catalogue: DesignCatalogue, seed: Seed? = nil,
              context: @escaping Context = { _ in (nil, nil) }, onLanded: () -> Void) async {
        let seed = seed ?? { activity in
            let lesson = context(activity)
            return await ActivityThumbnail.seed([activity], media: media, width: ActivityThumbnail.pageWidth,
                                                lessonTitle: lesson.title, day: lesson.day, catalogue: catalogue)
        }
        let urls = activities.map { Self.url(for: $0, lesson: context($0), in: catalogue) }
        wanted = Set(urls.compactMap { $0 })
        for url in held.subtracting(wanted) {
            cache.remove(for: url)
            held.remove(url)
        }
        for (activity, url) in zip(activities, urls) {
            // A render never suspends for a text, poll, write or colour page: yield before each page so the overlay's
            // animations and a second swipe get the main actor between pages, then stop if the window moved on.
            await Task.yield()
            if Task.isCancelled { return }
            guard let url, wanted.contains(url) else { continue }
            let landed = await seed(activity)
            guard cache.image(for: url) != nil else { continue }
            if wanted.contains(url) {
                held.insert(url)
                if landed { onLanded() }
            } else {
                cache.remove(for: url)
            }
        }
    }

    /// The overlay closed: nothing stays cached.
    func clear() {
        wanted = []
        for url in held { cache.remove(for: url) }
        held = []
    }

    private static func url(for activity: ActivitySummary, lesson: (title: String?, day: Int?), in catalogue: DesignCatalogue) -> URL? {
        URL(string: ActivityThumbnail.key(in: catalogue, for: activity, width: ActivityThumbnail.pageWidth,
                                          lessonTitle: lesson.title, day: lesson.day))
    }
}
