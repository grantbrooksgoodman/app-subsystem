//
//  ResolvedPackagesDependency.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

/// The dependency key that provides the packages recorded in the
/// app's `Package.resolved` file.
///
/// The key reads `Package.resolved` from the main bundle. Xcode
/// does not copy this file into the app bundle automatically – add
/// a Run Script build phase that embeds it, or configure the
/// project with the bootstrap script, which adds the phase for
/// you.
///
/// - SeeAlso: ``ResolvedPackage``
public enum ResolvedPackagesDependency: DependencyKey {
    // MARK: - Constants Accessors

    private typealias Strings = FoundationConstants.Strings.ResolvedPackagesDependency

    // MARK: - DependencyKey Conformance

    public static func resolve(
        _ dependencies: DependencyValues
    ) -> [ResolvedPackage] {
        guard let fileURL = dependencies.mainBundle.url(
            forResource: Strings.fileName,
            withExtension: nil
        ),
            let data = try? Data(contentsOf: fileURL),
            let resolution = try? dependencies.jsonDecoder.decode(
                PackageResolution.self,
                from: data
            ) else {
            return []
        }

        return resolution
            .pins
            .map {
                ResolvedPackage(
                    identity: $0.identity,
                    location: $0.location,
                    revision: $0.state.revision,
                    version: $0.state.version
                )
            }
            .filter { $0.displayVersion != nil }
            .sorted {
                $0.name.caseInsensitiveCompare($1.name) == .orderedAscending
            }
    }
}

public extension DependencyValues {
    /// The packages recorded in the app's `Package.resolved` file,
    /// sorted alphabetically by name.
    ///
    /// The array contains each recorded package that has a version
    /// or a revision. If the main bundle does not contain a
    /// `Package.resolved` file, or if the file cannot be decoded,
    /// the array is empty.
    var resolvedPackages: [ResolvedPackage] {
        get { self[ResolvedPackagesDependency.self] }
        set { self[ResolvedPackagesDependency.self] = newValue }
    }
}

private struct PackageResolution: Decodable {
    // MARK: - Types

    struct Pin: Decodable {
        /* MARK: Types */

        struct State: Decodable {
            let revision: String?
            let version: String?
        }

        /* MARK: Properties */

        let identity: String
        let location: String
        let state: State
    }

    // MARK: - Properties

    let pins: [Pin]
}
