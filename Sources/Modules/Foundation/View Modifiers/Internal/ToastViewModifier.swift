//
//  ToastViewModifier.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
@preconcurrency import Foundation
import SwiftUI

private struct ToastViewModifier: ViewModifier {
    // MARK: - Constants Accessors

    private typealias Floats = FoundationConstants.CGFloats.ToastView

    // MARK: - Properties

    @State
    private var appearanceEdge: Toast.AppearanceEdge?
    @State
    private var dismissWorkItem: DispatchWorkItem?
    private var onTap: (() -> Void)?
    @Binding
    private var toast: Toast?

    // MARK: - Init

    init(
        _ toast: Binding<Toast?>,
        onTap: (() -> Void)?
    ) {
        _toast = toast
        self.onTap = onTap
    }

    // MARK: - Body

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(
                alignment: toast?.type.appearanceEdge == .bottom ? .bottom : .top
            ) {
                toastView
            }
            .animation(
                .spring().speed(UIApplication.iOS28IsAvailable ? Floats.iOS28SpringAnimationSpeed : 1),
                value: toast
            )
            .onChange(of: toast) { oldValue, newValue in
                present()
                guard UIApplication.iOS28IsAvailable,
                      appearanceEdge == nil,
                      let toast = oldValue ?? newValue else { return }
                appearanceEdge = toast.type.appearanceEdge ?? appearanceEdge
            }
    }

    private var toastView: some View {
        Group {
            if let toast {
                VStack(spacing: 0) {
                    if toast.type.appearanceEdge == .bottom {
                        Spacer()
                    }

                    withOffset(
                        ToastView(
                            toast.type,
                            title: toast.title,
                            message: toast.message,
                            onTap: onTap
                        ) {
                            dismiss()
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .background { TouchProxy() }
                    )
                    .onSwipe(
                        toast.type.appearanceEdge == .bottom ? .down : .up
                    ) {
                        dismiss()
                    }

                    if toast.type.appearanceEdge == .top || toast.type.appearanceEdge == nil {
                        Spacer()
                    }
                }
                .transition(
                    .move(edge: toast.type.appearanceEdge == .bottom ? .bottom : .top)
                )
            }
        }
    }

    // MARK: - Auxiliary

    private func dismiss() {
        withAnimation { toast = nil }
        // TODO: Audit this.
//        if UIApplication.iOS28IsAvailable {
        Task.delayed(by: .seconds(1)) { @MainActor in
            Toast.hide()
        }
//        }

        dismissWorkItem?.cancel()
        dismissWorkItem = nil
    }

    private func padding(_ toast: Toast?) -> CGFloat {
        var padding: CGFloat = 0
        guard let appearanceEdge else {
            return padding
        }

        switch appearanceEdge {
        case .bottom: padding = Floats.bottomAppearanceEdgePadding
        case .top: padding = Floats.topAppearanceEdgePadding
        }
        return toast == nil ? -padding : padding
    }

    private func present() {
        guard let toast else { return }

        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        dismissWorkItem?.cancel()

        switch toast.perpetuation {
        case let .ephemeral(duration):
            let dismissTask: DispatchWorkItem = .init { dismiss() }
            dismissWorkItem = dismissTask
            Task.delayed(by: duration) { @MainActor in
                dismissTask.perform()
            }

        default: ()
        }
    }

    @ViewBuilder
    private func withOffset(_ toastView: some View) -> some View {
        if UIApplication.iOS28IsAvailable {
            toastView
                .padding(
                    appearanceEdge == .top ? .top : .bottom,
                    padding(toast)
                )
        } else {
            toastView
                .offset(
                    y: toast?.type.appearanceEdge == .bottom ? Floats.bottomAppearanceEdgeYOffset : Floats.topAppearanceEdgeYOffset
                )
        }
    }
}

extension View {
    func toast(
        _ toast: Binding<Toast?>,
        onTap: (() -> Void)? = nil
    ) -> some View {
        modifier(ToastViewModifier(
            toast,
            onTap: onTap
        ))
    }
}
