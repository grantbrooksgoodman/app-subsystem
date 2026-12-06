//
//  AKTranslationDelegate.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation

/* Proprietary */
import AlertKit
import Translator

@MainActor
struct TranslationDelegate: AlertKit.TranslationDelegate {
    // MARK: - Dependencies

    @Dependency(\.translationService) private var translator: TranslationService

    // MARK: - Init

    private init() {}

    // MARK: - AlertKit.TranslationDelegate Conformance

    func getTranslations(
        _ inputs: [TranslationInput],
        languagePair: LanguagePair,
        hud hudConfig: AlertKit.HUDConfig?,
        timeout timeoutConfig: AlertKit.TranslationTimeoutConfig
    ) async throws -> [Translation] {
        var hudConfigTuple: (Duration, Bool)?
        if let hudConfig {
            hudConfigTuple = (hudConfig.appearsAfter, hudConfig.isModal)
        }

        return try await translator.getTranslations(
            inputs,
            languagePair: languagePair,
            hud: hudConfigTuple,
            timeout: (timeoutConfig.duration, timeoutConfig.returnsInputsOnFailure)
        )
    }

    // MARK: - Register with Dependencies

    static func registerWithDependencies() {
        @Dependency(\.alertKitConfig) var alertKitConfig: AlertKit.Config
        alertKitConfig.registerTranslationDelegate(TranslationDelegate())
    }
}
