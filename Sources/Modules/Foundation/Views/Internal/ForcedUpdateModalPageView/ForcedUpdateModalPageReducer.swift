//
//  ForcedUpdateModalPageReducer.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI

/* Proprietary */
import Translator

struct ForcedUpdateModalPageReducer: Reducer {
    // MARK: - Dependencies

    @Dependency(\.build) private var build: Build
    @Dependency(\.coreKit) private var core: CoreKit
    @Dependency(\.translationService) private var translator: TranslationService
    @Dependency(\.uiApplication) private var uiApplication: UIApplication

    // MARK: - Actions

    enum Action {
        case viewAppeared

        case installButtonTapped

        case remoteAppIconImageReturned(UIImage?)
        case resolveFailed(Exception)
        case resolveReturned([TranslationOutputMap])
    }

    // MARK: - State

    struct State: Equatable {
        /* MARK: Properties */

        var appIconImage: Image?
        var shouldShowInstallButton = false
        var strings: [TranslationOutputMap] = ForcedUpdateModalPageViewStrings.defaultOutputMap
        var versionLabelText = ""
        var viewState: StatefulView.ViewState = .loading

        /* MARK: Computed Properties */

        fileprivate var installButtonRedirectURL: URL? {
            AppSubsystem
                .delegates
                .forcedUpdateModal?
                .installButtonRedirectURL
        }

        /* MARK: Init */

        init() {}
    }

    // MARK: - Init

    init() {}

    // MARK: - Reduce

    func reduce(
        into state: inout State,
        action: Action
    ) -> Effect<Action> {
        switch action {
        case .viewAppeared:
            state.appIconImage = AppIconImageUtility.shared.localAppIconImage.swiftUIImage
            if let installButtonRedirectURL = state.installButtonRedirectURL,
               uiApplication.canOpenURL(installButtonRedirectURL) {
                state.shouldShowInstallButton = true
            }

            state.versionLabelText = "v\(build.bundleVersion) (\(String(build.buildNumber))\(build.milestone.shortString)/\(build.bundleRevision.lowercased()))"

            @Sendable
            func hideInteractiveContent() {
                Task { @MainActor in
                    Toast.hide()

                    uiApplication
                        .windows
                        .first(where: { $0.tag == core.ui.semTag(for: "ROOT_OVERLAY_WINDOW") })?
                        .alpha = 0

                    uiApplication.dismissAlertControllers(animated: false)
                    uiApplication.dismissSheets(animated: false)
                    uiApplication.resignFirstResponders()

                    guard !build.isDeveloperModeEnabled else { return }
                    try? await Task.sleep(for: .milliseconds(100))
                    hideInteractiveContent()
                }
            }

            let hideInteractiveContentTask: Effect<Action> = .task { @MainActor in
                hideInteractiveContent()
                return .none
            }

            let remoteAppIconImageTask: Effect<Action> = .task {
                await .remoteAppIconImageReturned(AppIconImageUtility.shared.remoteAppIconImage)
            }

            let resolveTask: Effect<Action> = .task {
                do throws(Exception) {
                    return try await .resolveReturned(
                        translator.resolve(ForcedUpdateModalPageViewStrings.self)
                    )
                } catch {
                    return .resolveFailed(error)
                }
            }

            return hideInteractiveContentTask
                .merge(with: remoteAppIconImageTask)
                .merge(with: resolveTask)

        case .installButtonTapped:
            guard let installButtonRedirectURL = state.installButtonRedirectURL else {
                return .none
            }

            return .fireAndForget { @MainActor in
                uiApplication.open(installButtonRedirectURL)
            }

        case let .remoteAppIconImageReturned(remoteAppIconImage):
            guard let remoteAppIconImage else {
                return .none
            }

            state.appIconImage = .init(uiImage: remoteAppIconImage)

        case let .resolveFailed(exception):
            Logger.log(exception)
            state.viewState = .loaded

        case let .resolveReturned(strings):
            state.strings = strings
            state.viewState = .loaded
        }

        return .none
    }
}
