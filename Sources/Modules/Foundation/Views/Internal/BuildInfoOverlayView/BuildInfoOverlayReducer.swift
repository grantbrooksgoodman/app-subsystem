//
//  BuildInfoOverlayReducer.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI

struct BuildInfoOverlayReducer: Reducer {
    // MARK: - Constants Accessors

    private typealias Floats = FoundationConstants.CGFloats.BuildInfoOverlayView

    // MARK: - Types

    private enum CancelIDs {
        case restoreOpaqueAppearance
    }

    // MARK: - Dependencies

    @Dependency(\.build) private var build: Build
    @Dependency(\.buildInfoOverlayViewService) private var viewService: BuildInfoOverlayViewService

    // MARK: - Actions

    enum Action {
        case viewAppeared

        case buildInfoButtonLongPressed
        case buildInfoButtonTapped
        case sendFeedbackButtonTapped

        case breadcrumbsDidCapture
        case isDevModeMenuPresentedChanged(Bool)
        case restoreIndicatorColor
        case rootViewTapped
        case shouldUseTranslucentAppearanceChanged(Bool)
        case updateStatsLabelText
    }

    // MARK: - State

    struct State: Equatable {
        /* MARK: Properties */

        var buildInfoButtonText = ""
        var developerModeIndicatorDotColor: Color = AppSubsystem
            .delegates
            .buildInfoOverlayDotIndicatorColor?
            .developerModeIndicatorDotColor ?? .orange
        var isDevModeMenuPresented = false
        var longPressRecognitionDate: Date?
        var shouldUseTranslucentAppearance = false
        var statsLabelText = "Calculating..."
        var yOffset: CGFloat

        /* MARK: Computed Properties */

        var backgroundColor: Color {
            .black.opacity(shouldUseTranslucentAppearance ? 0.35 : 1)
        }

        var isDeveloperModeEnabled: Bool {
            Dependency(\.build.isDeveloperModeEnabled).wrappedValue
        }

        @MainActor
        var isUserInteractionDisabled: Bool {
            Dependency(\.uiApplication.isPresentingAlertController).wrappedValue ||
                RootWindowStatus.shared.rootView == .expiryPage
        }

        var sendFeedbackButtonText: String {
            Localized(SubsystemStringKey.sendFeedback).wrappedValue
        }

        @MainActor // swiftlint:disable:next identifier_name
        fileprivate var _statsLabelText: String {
            @Dependency(\.coreKit.utils.appMemoryFootprint) var appMemoryFootprint: Int?
            @Dependency(\.uiApplication.presentedViews.count) var presentedViewsCount: Int
            return "\(presentedViewsCount) views // \(appMemoryFootprint ?? 0)MB in use"
        }

        /* MARK: Init */

        init(
            _ yOffset: CGFloat = 0
        ) {
            self.yOffset = yOffset
        }
    }

    // MARK: - Init

    init() {}

    // MARK: - Reduce

    func reduce(
        into state: inout State,
        action: Action
    ) -> Effect<Action> {
        switch action {
        case .viewAppeared: // swiftlint:disable:next line_length
            state.buildInfoButtonText = "\(build.codeName) \(build.bundleVersion) (\(String(build.buildNumber))\(build.milestone.shortString)/\(build.bundleRevision.lowercased()))"
            return .task(priority: .background) {
                .updateStatsLabelText
            }

        case .buildInfoButtonLongPressed:
            guard build.isDeveloperModeEnabled else {
                return .none
            }

            state.longPressRecognitionDate = .now

            // A long press while the menu is already presented must
            // neither re-present it nor fall through to the tap.
            guard !state.isDevModeMenuPresented else {
                return .none
            }

            DevModeService.presentMenu()

        case .buildInfoButtonTapped:
            // The button's action also fires on release after a
            // recognized long press; that release must not present
            // the build information alert over the menu.
            if let longPressRecognitionDate = state.longPressRecognitionDate {
                state.longPressRecognitionDate = nil
                guard Date.now.timeIntervalSince(longPressRecognitionDate) > TimeInterval(Floats.longPressTapSuppressionInterval) else {
                    return .none
                }
            }

            return .fireAndForget { @MainActor in
                viewService.buildInfoButtonTapped()
            }

        case .sendFeedbackButtonTapped:
            return .fireAndForget { @MainActor in
                viewService.sendFeedbackButtonTapped()
            }

        case .breadcrumbsDidCapture:
            state.developerModeIndicatorDotColor = .red
            return .task(delay: .seconds(1.5)) {
                .restoreIndicatorColor
            }

        case let .isDevModeMenuPresentedChanged(isDevModeMenuPresented):
            state.isDevModeMenuPresented = isDevModeMenuPresented

        case .restoreIndicatorColor:
            state.developerModeIndicatorDotColor = AppSubsystem
                .delegates
                .buildInfoOverlayDotIndicatorColor?
                .developerModeIndicatorDotColor ?? .orange

        case .rootViewTapped:
            state.shouldUseTranslucentAppearance = true
            return .task(delay: .seconds(5)) {
                .shouldUseTranslucentAppearanceChanged(false)
            }
            .cancellable(
                id: CancelIDs.restoreOpaqueAppearance,
                cancelInFlight: true
            )

        case let .shouldUseTranslucentAppearanceChanged(shouldUseTranslucentAppearance):
            state.shouldUseTranslucentAppearance = shouldUseTranslucentAppearance

        case .updateStatsLabelText:
            state.statsLabelText = state._statsLabelText
            return .task(
                priority: .background,
                delay: .seconds(1)
            ) {
                .updateStatsLabelText
            }
        }

        return .none
    }
}
