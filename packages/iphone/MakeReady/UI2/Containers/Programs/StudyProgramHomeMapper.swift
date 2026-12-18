import Foundation

/// ui2-programs D5/D6 + study-program-home §2/§3: the program page from `AppState`. Pure.
enum StudyProgramHomeMapper {
    struct Input {
        /// The list-known title, shown while the program loads.
        var name: String
        var program: StudyProgram?
        /// Ordered by `position` (`AppState.lessonsFor(programId:)`).
        var lessons: [Lesson]
        /// As the endpoint returns them (D16).
        var enrollments: [ProgramEnrollment]
        /// D5: the program load failed this visit.
        var failed: Bool
        /// D7: the selected DayChip.
        var activeDay: Int
        /// The media the lessons' documents name (`AppState.mediaMap`), for the rail thumbnails.
        var media: [String: MediaMapEntry] = [:]
        /// The design catalogue the thumbnails' keys name (member-preview D11).
        var catalogue: DesignCatalogue
    }

    static func state(_ input: Input, timeZone: TimeZone) -> StudyProgramHomeScreen.State {
        let p = input.program
        let lessons = input.lessons.sorted { $0.position < $1.position }
        return StudyProgramHomeScreen.State(
            coverURL: p?.coverImageUrl ?? "",
            createdLabel: p.map { MembersHomeMapper.mediumDate($0.createdAt, timeZone: timeZone) } ?? "",
            authorName: p?.creatorName ?? "",
            leaderName: p.map { $0.leaderName ?? $0.creatorName ?? "" } ?? "",
            lessonCount: lessons.count,
            programName: p?.name ?? input.name,
            programDescription: p?.description ?? "",
            visibility: p.map { GroupDetailMapper.visibilityLabel($0.isPrivate ?? false) } ?? "",
            ageRange: p.map { GroupDetailMapper.ageLabel(ageRange($0)) } ?? "",
            maximumMembers: p.map { GroupDetailMapper.maxMembersLabel($0.maxMembers) } ?? "",
            memberDirectoryAccess: p.map {
                GroupDetailMapper.directoryAccessLabel($0.memberDirectoryAccess, memberDirectory: true)
            } ?? "",
            enrollmentNames: input.enrollments.map { $0.group?.name ?? "" },
            enrollmentPhotoURLs: input.enrollments.map { $0.group?.coverImageUrl ?? "" },
            enrollmentLeaders: input.enrollments.map { MemberProfileMapper.leaderShortName($0.group?.creator?.name) },
            enrollmentMemberCounts: input.enrollments.map { $0.group?._count?.members ?? 0 },
            dayCount: lessons.count,
            activeDay: min(max(input.activeDay, 1), max(lessons.count, 1)),
            lessonNumbers: lessons.map(\.position),
            lessonTitles: lessons.map { $0.title ?? "" },
            lessonDurations: lessons.map { lessonDuration(minutes(fromSeconds: $0.estimatedSeconds)) },
            lessonSlideImages: lessons.map { lesson in
                lesson.activities.sorted { $0.position < $1.position }.map { slideImage($0, media: input.media, lessonTitle: lesson.title, day: lesson.position, in: input.catalogue) }
            },
            lessonSlideLabels: lessons.map { $0.activities.sorted { $0.position < $1.position }.map(\.title) },
            // activity-slide-type-icon (owner 2026-11-09): a picture-less slide shows its kind's C-086 glyph, and
            // only a kind the editor opens is tappable (no "can't be edited yet" banner).
            lessonSlideGlyphs: lessons.map { $0.activities.sorted { $0.position < $1.position }.map { ActivityEntry.slideGlyph(for: $0.kind) } },
            lessonSlideEnabled: lessons.map { $0.activities.sorted { $0.position < $1.position }.map { ActivityEntry.isOpenable($0.kind) } },
            // D5: skeletons only with nothing cached; a failure over a cache keeps the page.
            loading: p == nil && !input.failed,
            failed: p == nil && input.failed,
            // lesson-sort D5, lesson-polish D4: the header sort button is enabled with a loaded program of 2 or more lessons.
            showsSortLessons: p != nil && lessons.count >= 2,
            // lesson-polish D5: a lesson's sort icon is enabled from 2 activities; the sort list
            // leaves the cover out, so it counts none (lesson-covers-everywhere D15).
            lessonSortEnabled: lessons.map { $0.activities.withoutCover.count >= 2 },
            // D13, D39, D49: the theme's name and base colour; a lesson with none, or one this catalogue lacks, shows no label.
            lessonThemeNames: lessons.map { input.catalogue.lessonTheme($0.theme)?.name ?? "" },
            lessonThemeColors: lessons.map { input.catalogue.lessonTheme($0.theme)?.palette.base ?? "" }
        )
    }

    /// The lesson's estimate in whole minutes, rounded up (`ceil(seconds / 60)`); nil without one.
    static func minutes(fromSeconds seconds: Int?) -> Int? {
        guard let seconds, seconds > 0 else { return nil }
        return (seconds + 59) / 60
    }

    /// D11: the row's meta — "N mins", "1 min" singular, "0 mins" for 0 or no estimate.
    static func lessonDuration(_ minutes: Int?) -> String {
        let n = minutes ?? 0
        return n == 1 ? "1 min" : "\(n) mins"
    }

    /// D6: the program's two flat bounds as Group's AgeRange (nil when neither is set).
    static func ageRange(_ program: StudyProgram) -> AgeRange? {
        guard program.ageRangeMin != nil || program.ageRangeMax != nil else { return nil }
        return AgeRange(min: program.ageRangeMin, max: program.ageRangeMax)
    }

    /// A slide's thumbnail URL: a canvas kind's rendered page or a poll's page — C-163, or C-162 when empty (D26/D19g, owner 2026-12-03; the `ActivityThumbnail` key), else a video's
    /// poster, else a YouTube clip's thumbnail; "" = the themed placeholder.
    /// A cover's key also carries the lesson's title and day (lesson-cover D20).
    static func slideImage(_ activity: ActivitySummary, media: [String: MediaMapEntry],
                           lessonTitle: String? = nil, day: Int? = nil, date: Date? = nil,
                           in catalogue: DesignCatalogue) -> String {
        let rendered = ActivityThumbnail.key(in: catalogue, for: activity, lessonTitle: lessonTitle, day: day,
                                             dateLine: date.flatMap { ActivityThumbnail.coverDateLine(activity, day: day, date: $0, in: catalogue) })
        if !rendered.isEmpty { return rendered }
        switch activity.document.renderable {
        case .video(let video):
            if let poster = video.posterMediaId.flatMap({ media[$0]?.posterUrl ?? media[$0]?.url }) { return poster }
            // video-polish fix: no poster of its own → the video's Cloudflare still. Never its `url`:
            // for a video that is the playback stream, not an image.
            return media[video.videoId]?.posterUrl ?? ""
        case .youtube(let clip):
            // D19: a youtube activity normally has a render key (returned above); the still is for an empty one.
            return "https://img.youtube.com/vi/\(clip.youtubeVideoId)/hqdefault.jpg"
        default:
            return ""
        }
    }
}
