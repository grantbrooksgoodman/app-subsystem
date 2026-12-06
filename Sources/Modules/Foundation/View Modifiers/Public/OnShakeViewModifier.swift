//
//  OnShakeViewModifier.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import SwiftUI
import UIKit

private struct OnShakeViewModifier: ViewModifier {
    // MARK: - Dependencies

    @Dependency(\.notificationCenter) private var notificationCenter: NotificationCenter

    // MARK: - Properties

    let action: () -> Void

    // MARK: - Init

    init(action: @escaping () -> Void) {
        self.action = action
    }

    // MARK: - Body

    func body(content: Content) -> some View {
        content
            .onAppear()
            .onReceive(
                notificationCenter.publisher(for: UIDevice.deviceDidShakeNotification)
            ) { _ in
                action()
            }
    }
}

private extension UIDevice {
    static let deviceDidShakeNotification = Notification.Name(rawValue: "deviceDidShakeNotification")
}

public extension UIWindow {
    /// Posts a device-shake notification when a shake motion ends.
    override func motionEnded(
        _ motion: UIEvent.EventSubtype,
        with event: UIEvent?
    ) {
        @Dependency(\.notificationCenter) var notificationCenter: NotificationCenter
        guard motion == .motionShake else { return }
        notificationCenter.post(
            name: UIDevice.deviceDidShakeNotification,
            object: nil
        )
    }
}

public extension View {
    /// Performs an action when the user shakes the device.
    ///
    /// - Parameter action: The closure to execute on shake.
    func onShake(
        perform action: @escaping () -> Void
    ) -> some View {
        modifier(OnShakeViewModifier(action: action))
    }
}
