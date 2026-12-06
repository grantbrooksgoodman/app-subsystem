//
//  HeaderView+FoundationExtensions.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI

@MainActor
public extension HeaderView.PeripheralButtonType {
    // MARK: - Constants Accessors

    private typealias Floats = FoundationConstants.CGFloats.HeaderView
    private typealias Strings = FoundationConstants.Strings.HeaderView

    // MARK: - Methods

    /// Returns a back-arrow image button.
    static func backButton(
        foregroundColor: Color = .accent,
        isEnabled: Bool = true,
        _ action: @escaping () -> Void
    ) -> HeaderView.PeripheralButtonType {
        .image(
            .init(
                image: .init(
                    foregroundColor: foregroundColor,
                    image: .init(systemName: Strings.backButtonImageSystemName),
                    size: .init(
                        width: Floats.backButtonImageSizeWidth,
                        height: Floats.backButtonImageSizeHeight
                    ),
                    weight: .medium
                ),
                isEnabled: isEnabled
            ) {
                action()
            }
        )
    }

    /// Returns a localized cancel text button.
    static func cancelButton(
        font: Font = .system(size: 17),
        foregroundColor: Color = .accent,
        isEnabled: Bool = true,
        _ action: @escaping () -> Void
    ) -> HeaderView.PeripheralButtonType {
        .text(
            .init(
                text: .init(
                    Localized(SubsystemStringKey.cancel).wrappedValue,
                    font: font,
                    foregroundColor: foregroundColor
                ),
                isEnabled: isEnabled
            ) {
                action()
            }
        )
    }

    /// Returns a localized done text button.
    static func doneButton(
        font: Font = .system(
            size: 17,
            weight: .semibold
        ),
        foregroundColor: Color = .accent,
        isEnabled: Bool = true,
        _ action: @escaping () -> Void
    ) -> HeaderView.PeripheralButtonType {
        .text(
            .init(
                text: .init(
                    Localized(SubsystemStringKey.done).wrappedValue,
                    font: font,
                    foregroundColor: foregroundColor
                ),
                isEnabled: isEnabled
            ) {
                action()
            }
        )
    }
}
