//
//  ResolvedPackage.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

/// A Swift package at the state recorded for it in the app's
/// `Package.resolved` file.
///
/// Use `ResolvedPackage` to identify the version of a package that
/// the app's project resolved – for example, to display the
/// versions of the app's dependencies. Access the full list
/// through the dependency system:
///
/// ```swift
/// @Dependency(\.resolvedPackages) var packages: [ResolvedPackage]
///
/// let alertKit = packages.first { $0.identity == "alert-kit" }
/// let versionString = alertKit?.displayVersion
/// ```
///
/// A package that resolves to a release version has a
/// ``version``. A package that resolves to a branch or to a
/// specific commit has only a ``revision``. Use
/// ``displayVersion`` when you need a single string that
/// describes either state.
///
/// - Important: Resolved packages are available only when the app
///   embeds its `Package.resolved` file in the main bundle.
///   Otherwise, the list is empty.
///
/// - SeeAlso: ``ResolvedPackagesDependency``
public struct ResolvedPackage: Hashable, Sendable {
    // MARK: - Constants Accessors

    private typealias Floats = FoundationConstants.CGFloats.ResolvedPackage
    private typealias Strings = FoundationConstants.Strings.ResolvedPackage

    // MARK: - Properties

    /// The identity that Swift Package Manager assigns to the
    /// package (for example, `"alert-kit"`).
    ///
    /// Use this value to look up a specific package.
    public let identity: String

    /// The location that the package resolves from – typically
    /// the URL of its source repository.
    public let location: String

    /// The identifier of the commit that the package resolves to,
    /// or `nil` if `Package.resolved` records no commit for the
    /// package.
    public let revision: String?

    /// The version that the package resolves to (for example,
    /// `"9.0.4"`), or `nil` if the package does not resolve to a
    /// release version.
    public let version: String?

    // MARK: - Computed Properties

    /// A string suitable for display that describes the state the
    /// package resolves to.
    ///
    /// The value is ``version`` when the package resolves to a
    /// release version. Otherwise, the value is the first seven
    /// characters of ``revision``. If the package has neither a
    /// version nor a revision, the value is `nil`.
    public var displayVersion: String? {
        version ?? revision.map {
            String($0.prefix(Int(Floats.abbreviatedRevisionLength)))
        }
    }

    /// The name of the package, suitable for display.
    ///
    /// The value is the last path component of ``location``,
    /// without the `.git` extension (for example, `"alert-kit"`
    /// for `"https://github.com/grantbrooksgoodman/alert-kit"`).
    /// If that value is empty, the name is ``identity``.
    public var name: String {
        var name = (location as NSString).lastPathComponent
        if name.hasSuffix(Strings.repositoryExtension) {
            name = name.dropSuffix(Strings.repositoryExtension.count)
        }

        return name.isEmpty ? identity : name
    }

    // MARK: - Init

    /// Creates a resolved package with the specified identity,
    /// location, revision, and version.
    ///
    /// - Parameters:
    ///   - identity: The identity that Swift Package Manager
    ///     assigns to the package.
    ///   - location: The location that the package resolves from.
    ///   - revision: The identifier of the commit that the package
    ///     resolves to.
    ///   - version: The version that the package resolves to.
    public init(
        identity: String,
        location: String,
        revision: String?,
        version: String?
    ) {
        self.identity = identity
        self.location = location
        self.revision = revision
        self.version = version
    }
}
