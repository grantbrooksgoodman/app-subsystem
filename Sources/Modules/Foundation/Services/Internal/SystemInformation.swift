//
//  SystemInformation.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

// swiftlint:disable line_length
enum SystemInformation {
    // MARK: - Types

    private enum SystemInformationError: Error {
        case malformedUTF8
        case posixError(POSIXErrorCode)
        case unknownError
    }

    // MARK: - Properties

    static let modelCode: String = {
        #if os(iOS) && !arch(x86_64) && !arch(i386)
        return (try? informationString(
            withLevels: CTL_HW,
            HW_MODEL
        )) ?? "Unknown"
        #else
        return (try? informationString(
            withLevels: CTL_HW,
            HW_MACHINE
        )) ?? "Unknown"
        #endif
    }()

    static let modelName: String = {
        #if os(iOS) && !arch(x86_64) && !arch(i386)
        return (try? informationString(
            withLevels: CTL_HW,
            HW_MACHINE
        )) ?? "Unknown"
        #else
        return (try? informationString(
            withLevels: CTL_HW,
            HW_MODEL
        )) ?? "Unknown"
        #endif
    }()

    static let osVersion: String = (try? informationString(
        withLevels: CTL_KERN,
        KERN_OSVERSION
    )) ?? "Unknown"

    // MARK: - Auxiliary

    private static func getInformation(withLevels: [Int32]) throws -> [Int8] {
        try withLevels.withUnsafeBufferPointer { levelsPointer throws -> [Int8] in
            var requiredSize = 0

            let preFlightResult = Darwin.sysctl(
                UnsafeMutablePointer<Int32>(mutating: levelsPointer.baseAddress),
                UInt32(withLevels.count),
                nil,
                &requiredSize,
                nil,
                0
            )

            if preFlightResult != 0 {
                throw POSIXErrorCode(rawValue: errno).map { SystemInformationError.posixError($0) } ?? SystemInformationError.unknownError
            }

            let arrayBufferData = [Int8](
                repeating: 0,
                count: requiredSize
            )

            let representedResult = arrayBufferData.withUnsafeBufferPointer { dataBuffer -> Int32 in
                Darwin.sysctl(
                    UnsafeMutablePointer<Int32>(mutating: levelsPointer.baseAddress),
                    UInt32(withLevels.count),
                    UnsafeMutableRawPointer(mutating: dataBuffer.baseAddress),
                    &requiredSize,
                    nil,
                    0
                )
            }

            if representedResult != 0 {
                throw POSIXErrorCode(rawValue: errno).map { SystemInformationError.posixError($0) } ?? SystemInformationError.unknownError
            }

            return arrayBufferData
        }
    }

    private static func informationString(
        withLevels: Int32...
    ) throws -> String {
        try stringFromSystemInformation(withLevels: withLevels)
    }

    private static func stringFromSystemInformation(
        withLevels: [Int32]
    ) throws -> String {
        let optionalString = try getInformation(withLevels: withLevels).withUnsafeBufferPointer { dataPointer -> String? in
            dataPointer
                .baseAddress
                .flatMap { String(validatingCString: $0) }
        }

        guard let returnedString = optionalString else {
            throw SystemInformationError.malformedUTF8
        }

        return returnedString
    }
}

// swiftlint:enable line_length
