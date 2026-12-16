//
//  Configuration.swift (type AppConfiguration)
//  MakeReady
//
//  Environment configuration for local development, staging, and production.
//  When DEV_MODE is YES (set in xcconfig), Profile shows an environment
//  switcher. The selected environment persists across launches via UserDefaults.
//

import Foundation

struct AppConfiguration {

    // MARK: - Developer Mode

    /// Whether DEV_MODE is enabled in the build configuration (xcconfig → Info.plist).
    /// When true, the user menu shows environment radio buttons.
    /// When false, the app always uses production URLs.
    static var devMode: Bool {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "DEV_MODE") as? String else {
            return false
        }
        return value.uppercased() == "YES"
    }

    // MARK: - Selected Environment

    /// User-selected environment, persisted in UserDefaults.
    /// Only meaningful when devMode is true — otherwise always production.
    enum SelectedEnvironment: String, CaseIterable {
        case local = "Local"
        case staging = "Staging"
        case production = "Production"
    }

    /// member-preview D8, D32: whether the Preview rows open the web viewer in `environment`. One static flag
    /// per environment (no remote config); Staging and Production flip with the member app's launch release.
    static func webLessonPreview(for environment: SelectedEnvironment) -> Bool {
        switch environment {
        case .local: return true
        case .staging: return false
        case .production: return false
        }
    }

    /// `webLessonPreview(for:)` for the environment the app is using now.
    static var webLessonPreview: Bool { webLessonPreview(for: selectedEnvironment) }

    private static let environmentKey = "selectedEnvironment"
    private static let localServerIPKey = "localServerIP"
    private static let localAPIPortKey = "localAPIPort"
    private static let localClientPortKey = "localClientPort"
    /// Default LAN IP for physical-device local development.
    /// Resolution order: LOCAL_SERVER_URL build setting (Debug.xcconfig) →
    /// compile-time DEBUG fallback → loopback. The LAN IP is compiled out of
    /// Staging/Release binaries so personal network IPs never ship.
    static var defaultLocalIP: String {
        if let value = Bundle.main.object(forInfoDictionaryKey: "LOCAL_SERVER_URL") as? String,
           !value.isEmpty {
            return value
        }
        #if DEBUG
        return "192.168.68.84"
        #else
        return "127.0.0.1"
        #endif
    }
    static let defaultAPIPort = "3010"
    // 8001 — the Dockerized Laravel client publishes 8001:8000 because another
    // local container (finpro-api) occupies host port 8000.
    static let defaultClientPort = "8001"

    /// User-specified local server IP address.
    /// Persisted in UserDefaults. Falls back to defaultLocalIP.
    static var localServerIP: String? {
        get {
            let saved = UserDefaults.standard.string(forKey: localServerIPKey)
            if let saved, !saved.isEmpty { return saved }
            // No value saved yet — persist and return the default
            UserDefaults.standard.set(defaultLocalIP, forKey: localServerIPKey)
            return defaultLocalIP
        }
        set {
            UserDefaults.standard.set(newValue, forKey: localServerIPKey)
        }
    }

    /// User-specified local API server port (Express, default 3010).
    /// Persisted in UserDefaults. Falls back to defaultAPIPort.
    static var localAPIPort: String {
        get {
            let saved = UserDefaults.standard.string(forKey: localAPIPortKey)
            if let saved, !saved.isEmpty { return saved }
            return defaultAPIPort
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespaces)
            UserDefaults.standard.set(trimmed.isEmpty ? defaultAPIPort : trimmed, forKey: localAPIPortKey)
        }
    }

    /// User-specified local web client port (Laravel, default 8000).
    /// Persisted in UserDefaults. Falls back to defaultClientPort.
    static var localClientPort: String {
        get {
            let saved = UserDefaults.standard.string(forKey: localClientPortKey)
            if let saved, !saved.isEmpty { return saved }
            return defaultClientPort
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespaces)
            UserDefaults.standard.set(trimmed.isEmpty ? defaultClientPort : trimmed, forKey: localClientPortKey)
        }
    }

    /// Call once at app startup to migrate stale local server IP.
    /// Removes any IP that is no longer reachable so the default takes over.
    static func migrateLocalServerIP() {
        guard devMode else { return }
        let saved = UserDefaults.standard.string(forKey: localServerIPKey)
        // Reset if the saved IP doesn't match the current default
        // (handles IP changes between networks)
        if let saved, saved != defaultLocalIP {
            UserDefaults.standard.set(defaultLocalIP, forKey: localServerIPKey)
        }
        // Migrate the old client-port default: 8000 now belongs to another
        // local container (finpro-api), so a saved "8000" would point previews
        // at the wrong service. Clearing it lets defaultClientPort apply.
        if UserDefaults.standard.string(forKey: localClientPortKey) == "8000" {
            UserDefaults.standard.removeObject(forKey: localClientPortKey)
        }
    }

    /// staging-fixtures D5: the environments the switcher and its health probes list. The
    /// staging build omits Local (a tester's phone cannot reach it).
    static func switcherEnvironments(for build: Environment) -> [SelectedEnvironment] {
        build == .staging ? [.staging, .production] : SelectedEnvironment.allCases
    }

    /// staging-fixtures D5: what a first launch selects. Staging in the staging build,
    /// Production everywhere else.
    static func defaultEnvironment(for build: Environment) -> SelectedEnvironment {
        build == .staging ? .staging : .production
    }

    /// staging-fixtures D6/D13: the fixture-login key from Info.plist (`FIXTURE_ACCESS_KEY`).
    /// Empty in Debug and Release, so those builds never show or use fixture sign-in.
    static var fixtureAccessKey: String {
        Bundle.main.object(forInfoDictionaryKey: "FIXTURE_ACCESS_KEY") as? String ?? ""
    }

    static var selectedEnvironment: SelectedEnvironment {
        get {
            guard devMode else { return .production }
            guard let raw = UserDefaults.standard.string(forKey: environmentKey),
                  let env = SelectedEnvironment(rawValue: raw) else {
                return defaultEnvironment(for: current) // Until explicitly changed
            }
            return env
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: environmentKey)
        }
    }

    // MARK: - Install Source Detection

    /// Determines how the app was installed on the device
    enum InstallSource {
        case xcode       // Installed via Xcode (USB or Simulator)
        case testFlight  // Installed via TestFlight
        case appStore    // From App Store

        static var current: InstallSource {
            #if targetEnvironment(simulator)
            return .xcode
            #else
            // TestFlight uses sandbox receipts — check receipt path directly
            // to avoid deprecated appStoreReceiptURL
            let sandboxReceiptURL = Bundle.main.bundleURL.appendingPathComponent("_MASReceipt/sandboxReceipt")
            if FileManager.default.fileExists(atPath: sandboxReceiptURL.path) {
                return .testFlight
            }
            // Xcode builds have embedded.mobileprovision
            if Bundle.main.path(forResource: "embedded", ofType: "mobileprovision") != nil {
                return .xcode
            }
            return .appStore
            #endif
        }

        var displayName: String {
            switch self {
            case .xcode: return "Xcode"
            case .testFlight: return "TestFlight"
            case .appStore: return "App Store"
            }
        }
    }

    // MARK: - Environment

    enum Environment: String {
        case debug = "Debug"
        case development = "Development"
        case staging = "Staging"
        case production = "Production"

        var displayName: String {
            return self.rawValue
        }
    }

    // MARK: - Current Environment

    static var current: Environment {
        #if DEBUG
        return .debug
        #elseif DEVELOPMENT
        return .development
        #elseif STAGING
        return .staging
        #else
        return .production
        #endif
    }

    // MARK: - API Configuration

    /// Base URL for API requests.
    /// When devMode is on, uses the selected environment.
    /// When devMode is off, always uses production.
    static var baseURL: String {
        guard devMode else { return "https://api.makeready.org" }

        switch selectedEnvironment {
        case .local:
            return localAPIBaseURL

        case .staging:
            return "https://staging.api.makeready.org"

        case .production:
            return "https://api.makeready.org"
        }
    }

    /// The Local API base URL resolved from the entered IP/port, **independent
    /// of the currently-selected environment**. Simulator → loopback; device →
    /// the Profile-screen IP. Lets the Profile screen preview + "Test
    /// connection" validate Local before actually switching to it.
    static var localAPIBaseURL: String {
        #if targetEnvironment(simulator)
        if let base = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String,
           !base.isEmpty {
            return base
        }
        return "http://127.0.0.1:\(localAPIPort)"
        #else
        return "http://\(localServerIP ?? defaultLocalIP):\(localAPIPort)"
        #endif
    }

    /// Base URL for the web client (Laravel), used for preview URLs, deep links, etc.
    /// When devMode is on, uses the selected environment.
    /// When devMode is off, always uses production.
    static var clientBaseURL: String {
        guard devMode else { return "https://app.makeready.org" }

        switch selectedEnvironment {
        case .local:
            return localClientBaseURL

        case .staging:
            return "https://staging.app.makeready.org"

        case .production:
            return "https://app.makeready.org"
        }
    }

    /// The Local web-client base URL resolved from the entered IP/port,
    /// **independent of the currently-selected environment** (see
    /// `localAPIBaseURL`). Simulator → loopback; device → the Profile-screen IP.
    static var localClientBaseURL: String {
        #if targetEnvironment(simulator)
        return "http://localhost:\(localClientPort)"
        #else
        return "http://\(localServerIP ?? defaultLocalIP):\(localClientPort)"
        #endif
    }

    /// Whether the app is using local development server
    static var isLocalDevelopment: Bool {
        return devMode && selectedEnvironment == .local
    }

    /// OAuth redirect URI scheme
    static let redirectScheme = "makeready"

    /// Bundle identifier (varies per environment)
    static var bundleIdentifier: String {
        return Bundle.main.bundleIdentifier ?? "com.makeready.app"
    }

    // MARK: - Debug Features

    /// Whether authentication bypass is available (dev mode + local only)
    static var allowAuthBypass: Bool {
        return devMode && selectedEnvironment == .local
    }

    /// Whether to show debug information in UI (dev mode only)
    static var showDebugInfo: Bool {
        return devMode
    }

    /// Whether this is running in production mode
    static var isProduction: Bool {
        return !devMode || selectedEnvironment == .production
    }

    // MARK: - Target Environment

    /// Whether running on simulator or physical device
    static var targetEnvironment: String {
        #if targetEnvironment(simulator)
        return "Simulator"
        #else
        return "Physical Device"
        #endif
    }

    // MARK: - Logging

    /// Log current configuration on app launch
    static func printConfiguration() {
        print("🔧 MakeReady Configuration")
        print("   Install Source: \(InstallSource.current.displayName)")
        print("   Target: \(targetEnvironment)")
        print("   Build: \(current.displayName)")
        print("   Dev Mode: \(devMode ? "ON" : "OFF")")
        if devMode {
            print("   Environment: \(selectedEnvironment.rawValue)")
        }
        print("   API URL: \(baseURL)")
        print("   Client URL: \(clientBaseURL)")
        print("   Bundle ID: \(bundleIdentifier)")
        print("   Auth Bypass: \(allowAuthBypass ? "Enabled" : "Disabled")")
    }
}

// MARK: - Local dev-login identity (ui2-fixtures D13)

/// Who a dev build signs in as on Local: the owner's own account, or the seeded fixture
/// owner (`npm run fixtures:reset` in the server container). Persisted in UserDefaults.
/// Only reachable when DEV_MODE is YES (Local is unreachable otherwise).
enum DevLoginIdentity: String, CaseIterable {
    case you
    case fixtures
    case newGroup

    var email: String {
        switch self {
        case .you: return "luke@lukekeith.com"
        case .fixtures: return "fixtures@makeready.local"
        case .newGroup: return "fixtures-new@makeready.local"
        }
    }

    var title: String {
        switch self {
        case .you: return "You"
        case .fixtures: return StagingFixture.full.title
        case .newGroup: return StagingFixture.newGroup.title
        }
    }

    private static let key = "devLoginIdentity"

    static var current: DevLoginIdentity {
        get { UserDefaults.standard.string(forKey: key).flatMap(DevLoginIdentity.init(rawValue:)) ?? .you }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }
}

// MARK: - Staging fixture (staging-fixtures D1)

/// Which seeded staging world the staging build signs in as. Persisted in UserDefaults.
/// Raw values are the C1/C2 `fixture` strings.
enum StagingFixture: String, CaseIterable {
    case full
    case newGroup = "new-group"

    var title: String {
        switch self {
        case .full: return "Fully populated"
        case .newGroup: return "New group"
        }
    }

    private static let key = "stagingFixture"

    static var current: StagingFixture {
        get { UserDefaults.standard.string(forKey: key).flatMap(StagingFixture.init(rawValue:)) ?? .full }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }
}
