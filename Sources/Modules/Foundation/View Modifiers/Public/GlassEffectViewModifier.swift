//
//  GlassEffectViewModifier.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI

public extension View {
    /// Applies the Liquid Glass effect to the view.
    ///
    /// - Parameters:
    ///   - isClear: Whether to use the clear variant of the glass
    ///     instead of the regular one. The default is `false`.
    ///   - edgePadding: The amount of padding to apply to all
    ///     edges of the view before applying the effect. The
    ///     default is `nil`, which applies no padding.
    ///   - shape: The shape of the glass. The default is a
    ///     capsule.
    ///   - tint: The color with which to tint the glass. The
    ///     default is `nil`, which applies no tint.
    func glassEffect(
        isClear: Bool = false,
        padding edgePadding: CGFloat? = nil,
        shape: some Shape = .capsule,
        tint: Color? = nil
    ) -> some View {
        if let edgePadding {
            padding(.all, edgePadding)
                .glassEffect(
                    (isClear ? Glass.clear : .regular)
                        .tint(tint),
                    in: shape
                )
                .eraseToAnyView()
        } else {
            glassEffect(
                (isClear ? Glass.clear : .regular)
                    .tint(tint),
                in: shape
            )
            .eraseToAnyView()
        }
    }
}
