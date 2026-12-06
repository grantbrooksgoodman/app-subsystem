//
//  Locale+FoundationExtensions.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

public extension Locale {
    /// The two-letter language code of the device, falling back to
    /// `"en"` when unavailable.
    static var systemLanguageCode: String {
        @Dependency(\.currentLocale) var currentLocale: Locale
        @Dependency(\.mainBundle) var mainBundle: Bundle

        let bundleLanguage = mainBundle.preferredLocalizations.first
        let localeLanguage = Locale.preferredLanguages.first
        let currentLocaleLanguage = currentLocale.language.languageCode?.identifier

        guard let languageCode = bundleLanguage ?? localeLanguage ?? currentLocaleLanguage,
              languageCode.count >= 2 else {
            return "en"
        }

        return languageCode.components[0 ... 1].joined()
    }
}
