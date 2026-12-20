//
//  FoundationConstants+ResolvedPackage.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

// MARK: - CGFloat

extension FoundationConstants.CGFloats {
    enum ResolvedPackage {
        static let abbreviatedRevisionLength: CGFloat = 7
    }
}

// MARK: - String

extension FoundationConstants.Strings {
    enum ResolvedPackage {
        static let repositoryExtension = ".git"
    }
}
