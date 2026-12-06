//
//  ConnectionAlert.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import UIKit

/* Proprietary */
import AlertKit

@MainActor
enum ConnectionAlert {
    // MARK: - Present

    static func present() async {
        @Dependency(\.uiApplication) var uiApplication: UIApplication

        var actions: [AKAction] = [.cancelAction(title: "OK")]
        if let settingsURL = URL(string: massageRedirectionKey("oddUdfstgb")),
           uiApplication.canOpenURL(settingsURL) {
            let settingsAction: AKAction = .init(Localized(SubsystemStringKey.settings).wrappedValue) {
                Task { @MainActor in
                    @Dependency(\.uiApplication) var uiApplication: UIApplication
                    uiApplication.open(settingsURL)
                }
            }

            actions.append(settingsAction)
        }

        await AKAlert(
            message: Localized(SubsystemStringKey.noInternetMessage).wrappedValue,
            actions: actions
        ).present(translating: [])
    }

    // MARK: - Auxiliary

    private static func massageRedirectionKey(_ string: String) -> String {
        var lowercasedString = string.lowercased().ciphered(by: 12)
        lowercasedString = lowercasedString.replacingOccurrences(
            of: "g",
            with: "-"
        )

        lowercasedString = lowercasedString.replacingOccurrences(
            of: "n",
            with: ":"
        )

        var capitalizedCharacters = [String]()
        for (index, character) in lowercasedString.components.enumerated() {
            capitalizedCharacters.append(
                (index == 0 || index == 4) ? character.uppercased() : character
            )
        }

        return capitalizedCharacters.joined()
    }
}
