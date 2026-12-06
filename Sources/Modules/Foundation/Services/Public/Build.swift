//
//  Build.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

/// The build configuration for the current app, including
/// version information, milestone, expiry, and runtime diagnostics.
///
/// `Build` is created once during ``AppSubsystem`` initialization and
/// is available through the dependency system:
///
/// ```swift
/// @Dependency(\.build) var build: Build
/// ```
///
/// It exposes both static metadata – such as the code name, milestone,
/// and App Store build number – and dynamic properties that are
/// derived at runtime, including the build SKU, bundle revision,
/// expiry date, and network reachability status.
///
/// ## Milestones
///
/// Every build belongs to a ``Milestone`` that indicates its
/// position in the release cycle. Certain subsystem behaviors –
/// such as Developer Mode availability and timebomb enforcement –
/// are gated on the current milestone.
///
/// ## Build Expiry
///
/// Prerelease builds include a 30-day evaluation period. When the
/// period elapses, the subsystem replaces the app's root view with
/// a full-screen gate that requires the user to enter the
/// ``expirationOverrideCode`` before the app can continue. If the
/// code is not entered within 30 seconds, the app exits.
///
/// The ``expiryDate``, ``isTimebombActive``,
/// ``expirationOverrideCode``, and ``expiryInfoString`` properties
/// expose the current state of this mechanism. General-release
/// builds are exempt – the timebomb is never activated when the
/// milestone is ``Milestone/generalRelease``.
///
/// - SeeAlso: ``BuildDependency``
public final class Build: @unchecked Sendable {
    // MARK: - Constants Accessors

    private typealias Floats = FoundationConstants.CGFloats.Build
    private typealias Strings = FoundationConstants.Strings.Build

    // MARK: - Types

    /// The release cycle stage of a build.
    ///
    /// Each milestone has a single-character ``shortString``
    /// representation used in build SKUs and bundle version
    /// identifiers.
    public enum Milestone: String {
        /* MARK: Cases */

        /// A very early development build.
        /// Typically builds 0-1500.
        case preAlpha = "pre-alpha"

        /// An early development build with core features in
        /// progress.
        /// Typically builds 1,500 to 3,000.
        case alpha

        /// A feature-complete build undergoing testing.
        /// Typically builds 3,000 to 6,000.
        case beta

        /// A build that is a candidate for general release.
        /// Typically builds 6,000 onwards.
        case releaseCandidate = "release candidate"

        /// A production release distributed through the App Store.
        ///
        /// General-release builds are exempt from build expiry
        /// and do not enable Developer Mode.
        case generalRelease = "general"

        /* MARK: Properties */

        /// A single-character abbreviation for this milestone.
        ///
        /// The abbreviation is appended to build numbers and SKUs
        /// to indicate the milestone (for example, `"b"` for beta).
        public var shortString: String {
            switch self {
            case .preAlpha: "p"
            case .alpha: "a"
            case .beta: "b"
            case .releaseCandidate: "c"
            case .generalRelease: "g"
            }
        }
    }

    // MARK: - Dependencies

    @Dependency(\.buildSKUDateFormatter) private var buildSKUDateFormatter: DateFormatter
    @Dependency(\.currentCalendar) private var calendar: Calendar
    @Dependency(\.expiryInfoStringDateFormatter) private var expiryInfoStringDateFormatter: DateFormatter
    @Dependency(\.mainBundle) private var mainBundle: Bundle

    // MARK: - Properties

    /// The build number of the most recent App Store release.
    ///
    /// This value is used to compute the ``revisionBuildNumber`` and
    /// ``bundleRevision``.
    public let appStoreBuildNumber: Int

    /// The internal code name for the current release.
    public let codeName: String

    /// The public-facing product name used in general-release builds.
    public let finalName: String

    /// A Boolean value that indicates whether logging is enabled for
    /// this build.
    public let loggingEnabled: Bool

    /// The release cycle stage of this build.
    public let milestone: Milestone

    private let reachability: Reachability?

    // MARK: - Computed Properties

    /// The major version number extracted from the bundle version
    /// string.
    public var appStoreReleaseVersion: Int {
        getAppStoreReleaseVersion()
    }

    /// The build number read from the bundle's `CFBundleVersion`.
    public var buildNumber: Int {
        getBuildNumber()
    }

    /// A unique SKU string that encodes the build date, a
    /// three-letter code-name abbreviation, the build number, and
    /// the milestone.
    public var buildSKU: String {
        getBuildSKU()
    }

    /// An alphabetic revision identifier derived from the number of
    /// builds since the last App Store release.
    ///
    /// Each group of 150 builds past ``appStoreBuildNumber``
    /// advances the identifier by one letter: `A` through `Z`, then
    /// `AA` through `AZ`, `BA` through `BZ`, and so on. The first
    /// 150 builds after a release produce `A`.
    ///
    /// The build-info overlay, the forced-update modal, and the
    /// metadata attachment that ``ReportDelegate`` composes include
    /// this value. Keep ``appStoreBuildNumber`` current with each
    /// App Store release so that the identifier starts over at `A`.
    public var bundleRevision: String {
        getBundleRevision()
    }

    /// The short bundle version string (for example, `"1.2.3"`).
    public var bundleVersion: String {
        getBundleVersion()
    }

    /// The six-digit code required to bypass build expiry.
    ///
    /// This code is derived deterministically from ``codeName``
    /// and remains stable across launches of the same build. The
    /// first, middle, and last characters of the code name each
    /// contribute their two-digit position in the English alphabet;
    /// characters outside the English alphabet contribute `00`.
    /// When the evaluation period has elapsed, the subsystem
    /// prompts the user to enter this code before allowing
    /// continued use of the app.
    public var expirationOverrideCode: String {
        getExpirationOverrideCode()
    }

    /// The date on which this build's evaluation period ends.
    ///
    /// Calculated as 30 days after the build date recorded in
    /// `CFBuildDate`. If `CFBuildDate` is absent, unset, or cannot
    /// be parsed, the build date is treated as the current date,
    /// so the evaluation period never ends. When the current date
    /// is past this value and ``isTimebombActive`` is `true`, the
    /// subsystem presents the expiry gate on launch.
    public var expiryDate: Date {
        getExpiryDate()
    }

    /// A human-readable string describing the build's expiry
    /// status.
    ///
    /// Before the evaluation period ends, the string includes the
    /// expiry date and a recommendation to update the build. After
    /// the period has elapsed, it states that the evaluation period
    /// has ended. The build-info overlay displays this string when
    /// the timebomb is active.
    public var expiryInfoString: String {
        getExpiryInfoString()
    }

    /// A Boolean value that indicates whether Developer Mode is
    /// enabled.
    ///
    /// Developer mode is always disabled in general-release builds.
    public var isDeveloperModeEnabled: Bool {
        getIsDeveloperModeEnabled()
    }

    /// A Boolean value that indicates whether the device currently
    /// has network connectivity.
    public var isOnline: Bool {
        getNetworkStatus()
    }

    /// A Boolean value that indicates whether the build expiry
    /// timebomb is active.
    ///
    /// When this value is `true` and the current date is past
    /// ``expiryDate``, the subsystem replaces the app's root
    /// view with an expiry gate on launch. The gate requires the
    /// user to enter the ``expirationOverrideCode`` within
    /// 30 seconds to continue.
    ///
    /// The timebomb defaults to `true` for all prerelease
    /// milestones and is always `false` for general-release
    /// builds. In Developer Mode, the timebomb can be toggled
    /// at runtime through the Developer Mode action menu.
    public var isTimebombActive: Bool {
        getIsTimebombActive()
    }

    /// A deterministic, alphanumeric project identifier derived from
    /// the code name and first compile date.
    public var projectID: String {
        getProjectID()
    }

    /// The number of builds since the last App Store release.
    ///
    /// This value is ``buildNumber`` minus ``appStoreBuildNumber``,
    /// or `0` if ``buildNumber`` is less than
    /// ``appStoreBuildNumber``.
    public var revisionBuildNumber: Int {
        getRevisionBuildNumber()
    }

    private var buildDateUnixDouble: TimeInterval {
        getBuildDateUnixDouble()
    }

    private var firstCompileDate: Date {
        getFirstCompileDate()
    }

    private var infoDictionary: [String: Any] {
        mainBundle.infoDictionary ?? [:]
    }

    // MARK: - Init

    init(
        appStoreBuildNumber: Int,
        codeName: String,
        finalName: String,
        loggingEnabled: Bool,
        milestone: Milestone
    ) {
        self.appStoreBuildNumber = appStoreBuildNumber
        self.codeName = codeName
        self.finalName = finalName
        self.loggingEnabled = loggingEnabled
        self.milestone = milestone

        reachability = try? Reachability()
        try? reachability?.startNotifier()

        Task(priority: .background) { @MainActor in
            await listenForForcedUpdateStatusChanges()
        }
    }

    // MARK: - Setters

    func setIsDeveloperModeEnabled(
        _ isDeveloperModeEnabled: Bool
    ) {
        @Persistent(.hidesBuildInfoOverlay)
        var hidesBuildInfoOverlay: Bool?
        if !isDeveloperModeEnabled,
           let hidesBuildInfoOverlay,
           hidesBuildInfoOverlay {
            BuildInfoOverlay.show()
        }

        @Persistent(.isDeveloperModeEnabled)
        var persistedValue: Bool?
        persistedValue = isDeveloperModeEnabled
        if isDeveloperModeEnabled {
            setIsTimebombActive(isTimebombActive)
        } else {
            setIsTimebombActive(milestone != .generalRelease)
        }
    }

    func setIsTimebombActive(_ isTimebombActive: Bool) {
        @Persistent(.isTimebombActive)
        var persistedValue: Bool?
        persistedValue = isTimebombActive
    }

    // MARK: - Computed Property Getters

    private func getAppStoreReleaseVersion() -> Int {
        Int(bundleVersion.components(separatedBy: ".").first ?? "") ?? 0
    }

    private func getBuildDateUnixDouble() -> TimeInterval {
        guard let cfBuildDate = infoDictionary[Strings.buildDateKey] as? String,
              cfBuildDate != Strings.unsetBuildDateValue,
              let buildDateUnixDouble = TimeInterval(cfBuildDate) else {
            return floor(Date.now.timeIntervalSince1970)
        }

        return buildDateUnixDouble
    }

    private func getBuildNumber() -> Int {
        Int(infoDictionary["CFBundleVersion"] as? String ?? "") ?? 0
    }

    private func getBuildSKU() -> String {
        let formattedBuildDateString = buildSKUDateFormatter.string(from: Date(timeIntervalSince1970: buildDateUnixDouble))

        var threeLetterID = codeName.uppercased()
        if codeName.count > 3 {
            threeLetterID = firstMiddleAndLastCharacters(of: codeName)
                .joined()
                .uppercased()
        }

        return "\(formattedBuildDateString)-\(threeLetterID)-\(String(format: "%06d", getBuildNumber()))\(milestone.shortString)"
    }

    private func getBundleRevision() -> String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        var remainder = getRevisionBuildNumber() / 150
        var revisionLetters = ""

        repeat {
            revisionLetters.insert(
                alphabet[remainder % alphabet.count],
                at: revisionLetters.startIndex
            )

            remainder = remainder / alphabet.count - 1
        } while remainder >= 0

        return revisionLetters
    }

    private func getBundleVersion() -> String {
        infoDictionary["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }

    private func getExpirationOverrideCode() -> String {
        let characters = firstMiddleAndLastCharacters(of: codeName)
        guard !characters.isEmpty else {
            return "000000"
        }

        return characters.map { letter in
            String(
                format: "%02d",
                letter.alphabeticalPosition ?? 0
            )
        }.joined()
    }

    private func getExpiryDate() -> Date {
        let buildDate = Date(timeIntervalSince1970: buildDateUnixDouble).comparator
        let expiryDate = calendar.date(
            byAdding: .day,
            value: Int(Floats.evaluationPeriodDays),
            to: buildDate
        ) ?? buildDate.addingTimeInterval(Floats.evaluationPeriodDays * Floats.secondsPerDay)

        return expiryDate.comparator
    }

    private func getExpiryInfoString() -> String {
        let expiryDate = getExpiryDate()
        let expiryDateComponents = calendar.dateComponents(
            [.day],
            from: Date.now.comparator,
            to: expiryDate.comparator
        )

        guard let daysUntilExpiry = expiryDateComponents.day else {
            return .init()
        }

        var expiryInfoString = "The evaluation period for this build will expire on ⌘\(expiryInfoStringDateFormatter.string(from: expiryDate))⌘."
        expiryInfoString += " After this date, the entry of a six-digit expiration override code will be required to continue using this software."
        expiryInfoString += " It is strongly encouraged that the build be updated before the end of the evaluation period."

        guard daysUntilExpiry <= 0 else {
            return expiryInfoString
        }

        return "The evaluation period for this build ended on ⌘\(expiryInfoStringDateFormatter.string(from: expiryDate))⌘."
    }

    private func getFirstCompileDate() -> Date {
        var timeInterval: TimeInterval = floor(Date.now.timeIntervalSince1970)
        if let firstCompileDateString = infoDictionary[Strings.firstCompileDateKey] as? String {
            timeInterval = .init(firstCompileDateString) ?? timeInterval
        }

        return .init(timeIntervalSince1970: timeInterval).comparator
    }

    private func getIsDeveloperModeEnabled() -> Bool {
        @Persistent(.isDeveloperModeEnabled)
        var persistedValue: Bool?
        return milestone == .generalRelease ? false : persistedValue ?? false
    }

    private func getIsTimebombActive() -> Bool {
        @Persistent(.isTimebombActive)
        var persistedValue: Bool?
        return milestone == .generalRelease ? false : persistedValue ?? true
    }

    private func getNetworkStatus() -> Bool {
        guard let reachability else { return false }
        return reachability.connection != .unavailable
    }

    private func getProjectID() -> String {
        // Normalize code name

        let codeName = codeName.lowercasedTrimmingWhitespaceAndNewlines

        // Get code name letter positions

        let characters = firstMiddleAndLastCharacters(of: codeName.isEmpty ? "template" : codeName)
        let firstLetterPosition = characters.first?.alphabeticalPosition ?? 13
        let lastLetterPosition = characters.last?.alphabeticalPosition ?? 13
        let middleLetter = characters.itemAt(1) ?? "A"
        let middleLetterPosition = middleLetter.alphabeticalPosition ?? 13

        // Calculate numeric ID

        let dateComponents = calendar.dateComponents(
            [.day, .month, .year],
            from: firstCompileDate
        )

        guard let day = dateComponents.day,
              let month = dateComponents.month,
              let year = dateComponents.year else {
            return .init()
        }

        let numericID = String(firstLetterPosition * middleLetterPosition * lastLetterPosition * (day * month * year)).digits

        // Build alphanumeric ID

        var alphanumericIDComponents = [String]()
        numericID.compactMap { Int(String($0)) }.forEach { digit in
            alphanumericIDComponents.append(String(digit))
            alphanumericIDComponents.append(middleLetter.ciphered(by: digit).uppercased())
        }

        alphanumericIDComponents = Array(alphanumericIDComponents.unique.prefix(8))

        // If ID is too short, continuously add ciphered middle letter until 8 characters

        var currentLetter = middleLetter
        while alphanumericIDComponents.count < 8 {
            guard let position = currentLetter.alphabeticalPosition else { break }
            currentLetter = currentLetter.ciphered(by: position)

            guard !alphanumericIDComponents.contains(currentLetter) else { continue }
            alphanumericIDComponents.append(currentLetter)
        }

        return alphanumericIDComponents.joined()
    }

    private func getRevisionBuildNumber() -> Int {
        buildNumber - appStoreBuildNumber < 0 ? 0 : buildNumber - appStoreBuildNumber
    }

    // MARK: - Forced Update Modal Listener

    @MainActor
    private func listenForForcedUpdateStatusChanges() async {
        guard AppSubsystem.delegates.forcedUpdateModal != nil else { return }
        for await isForcedUpdateRequired in SharedState(\.isForcedUpdateRequired)
            .projectedValue
            .changes where isForcedUpdateRequired {
            BuildExpiryAlert
                .shared
                .dismiss(triggerBuildExpiryOverride: false)

            RootWindowStatus.shared.rootView = .forcedUpdateModalPage
            break
        }
    }
}

private extension Build {
    func firstMiddleAndLastCharacters(
        of string: String
    ) -> [String] {
        guard let firstCharacter = string.first,
              let lastCharacter = string.last else {
            return []
        }

        let middleIndex = string.index(
            string.startIndex,
            offsetBy: Int((Double(string.count) / 2).rounded(.down))
        )

        return [
            String(firstCharacter),
            String(string[middleIndex]),
            String(lastCharacter),
        ]
    }
}

private enum BuildSKUDateFormatterDependency: DependencyKey {
    static func resolve(_: DependencyValues) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "ddMMyy"
        formatter.locale = .init(identifier: "en_US_POSIX")
        return formatter
    }
}

private enum ExpiryInfoStringDateFormatterDependency: DependencyKey {
    static func resolve(_: DependencyValues) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = .init(identifier: "en_US_POSIX")
        return formatter
    }
}

private extension DependencyValues {
    var buildSKUDateFormatter: DateFormatter {
        get { self[BuildSKUDateFormatterDependency.self] }
        set { self[BuildSKUDateFormatterDependency.self] = newValue }
    }

    var expiryInfoStringDateFormatter: DateFormatter {
        get { self[ExpiryInfoStringDateFormatterDependency.self] }
        set { self[ExpiryInfoStringDateFormatterDependency.self] = newValue }
    }
}
