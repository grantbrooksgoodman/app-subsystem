//
//  AKReportDelegate.swift
//
//  Created by Grant Brooks Goodman.
//  Copyright © NEOTechnica Corporation. All rights reserved.
//

/* Native */
import Foundation
import MessageUI

/* Proprietary */
import AlertKit

/// A service that composes and sends error reports, bug reports, and
/// user feedback via e-mail.
///
/// `ReportDelegate` conforms to `AlertKit.ReportDelegate` and serves
/// as the bridge between the subsystem's error-handling infrastructure
/// and the device's mail composer. When the logger encounters a
/// reportable exception – or when the user triggers a "Send Feedback" or
/// "Report Bug" action – this delegate assembles an e-mail with
/// diagnostic attachments and presents the mail composer.
///
/// ## Registration
///
/// The subsystem calls ``registerWithDependencies()`` during
/// initialization to install the delegate with AlertKit:
///
/// ```swift
/// ReportDelegate.registerWithDependencies()
/// ```
///
/// You can also access the delegate through the dependency system:
///
/// ```swift
/// @Dependency(\.reportDelegate) var reportDelegate: ReportDelegate
/// ```
///
/// ## Attachments
///
/// Each composed message may include:
///
/// - **Logger session record** – the full log output for the current
///   session. An error report also includes the session record of
///   each domain the error was logged to.
/// - **Metadata** – a JSON file containing the build SKU, bundle
///   version, device model, OS version, connection status, and (when
///   applicable) error details.
///
/// - Note: All members of this type are isolated to the main actor.
///   If the device is not configured for e-mail, the delegate logs
///   the issue and presents an error alert instead of the mail
///   composer.
@MainActor
public struct ReportDelegate: @MainActor AlertKit.ReportDelegate, Sendable {
    // MARK: - Dependencies

    @Dependency(\.alertKitConfig) private var alertKitConfig: AlertKit.Config
    @Dependency(\.build) private var build: Build
    @Dependency(\.timestampDateFormatter) private var dateFormatter: DateFormatter
    @Dependency(\.fileManager) private var fileManager: FileManager
    @Dependency(\.jsonEncoder) private var jsonEncoder: JSONEncoder
    @Dependency(\.mailComposer) private var mailComposer: MailComposer
    @Dependency(\.uiApplication) private var uiApplication: UIApplication

    // MARK: - Properties

    private var bundleVersionString: String {
        "\(build.milestone == .generalRelease ? build.finalName : build.codeName) (\(build.bundleVersion))"
    }

    // MARK: - Init

    fileprivate init() {}

    // MARK: - AlertKit.ReportDelegate Conformance

    /// Composes and presents an error report for the given error.
    ///
    /// The report includes the error's description, code, and any
    /// associated user info, along with the standard diagnostic
    /// attachments.
    ///
    /// - Parameter error: The error to report.
    public func fileReport(_ error: any AlertKit.Errorable) {
        Task {
            await composeMessage(
                subject: "\(bundleVersionString) Error Report",
                body: nil,
                prompt: nil,
                error: error
            )
        }
    }

    // MARK: - Register with Dependencies

    /// Registers the report delegate with AlertKit's configuration.
    ///
    /// The subsystem calls this method during initialization so
    /// that AlertKit can present error-report prompts through this
    /// delegate.
    public static func registerWithDependencies() {
        @Dependency(\.alertKitConfig) var alertKitConfig: AlertKit.Config
        alertKitConfig.registerReportDelegate(ReportDelegate())
    }

    // MARK: - Report Bug

    /// Composes and presents a bug report.
    ///
    /// The message body includes a prompt asking the user to
    /// describe the issue and the steps to reproduce it.
    public func reportBug() {
        Task {
            await composeMessage(
                subject: "\(bundleVersionString) Bug Report",
                body: "In the appropriate section, please describe the error encountered and the steps to reproduce it.",
                prompt: "Description/Steps to Reproduce",
                error: nil
            )
        }
    }

    // MARK: - Send Feedback

    /// Composes and presents a general feedback message.
    ///
    /// The message body includes a prompt inviting the user to
    /// share general feedback.
    public func sendFeedback() {
        Task {
            await composeMessage(
                subject: "\(bundleVersionString) Feedback Report",
                body: "Any general feedback is appreciated in the appropriate section.",
                prompt: "General Feedback",
                error: nil
            )
        }
    }

    // MARK: - Auxiliary

    private func composeMessage(
        subject: String,
        body: String?,
        prompt: String?,
        error: (any AlertKit.Errorable)?
    ) async {
        func compose(
            body: String?,
            prompt: String?
        ) {
            var bodyTuple: (String, Bool)?

            if let body,
               let prompt {
                var bodyHTML = "<i>\(body.split(separator: ".")[0]).</i><p></p><b>\(prompt):</b><p></p>"
                if body.split(separator: ".").count > 1 {
                    bodyHTML = "<i>\(body.split(separator: ".")[0]).<p></p>\(body.split(separator: ".")[1]).</i><p></p>"
                }
                bodyTuple = (bodyHTML, true)
            }

            var sessionRecordFilePaths = [Logger.sessionRecordFilePath]
            if let error {
                sessionRecordFilePaths += Logger
                    .sessionRecordDomains(forExceptionWithID: error.id)
                    .map { Logger.sessionRecordFilePath(for: $0) }
            }

            var attachments = sessionRecordFilePaths.compactMap {
                loggerSessionRecordAttachment(at: $0)
            }

            if let reportMetadataAttachment = reportMetadataAttachment(error) {
                attachments.append(reportMetadataAttachment)
            }

            mailComposer.compose(
                subject: subject,
                body: bodyTuple,
                recipients: ["me@grantbrooks.io"],
                attachments: attachments
            )

            mailComposer.onComposeFinished { onComposeFinished($0) }
        }

        guard mailComposer.canSendMail else {
            let exception: Exception = .init(
                "Device is not configured for e-mail.",
                isReportable: false,
                userInfo: [Exception.UserInfo.userFacingDescriptor.rawValue: Localized(SubsystemStringKey.noEmail).wrappedValue],
                metadata: .init(sender: self)
            )

            Logger.log(exception)
            return await AKErrorAlert(
                exception,
                dismissButtonTitle: Localized(SubsystemStringKey.dismiss).wrappedValue
            ).present(translating: [])
        }

        guard let body,
              let prompt else {
            return compose(
                body: nil,
                prompt: nil
            )
        }

        guard let translationDelegate = alertKitConfig.translationDelegate else { return }

        do {
            let translations = try await translationDelegate.getTranslations(
                [
                    .init(body),
                    .init(prompt),
                ],
                languagePair: .system,
                hud: alertKitConfig.translationHUDConfig,
                timeout: alertKitConfig.translationTimeoutConfig
            )

            compose(
                body: translations
                    .first(where: { $0.input.value == body })?
                    .output ?? body,
                prompt: translations
                    .first(where: { $0.input.value == prompt })?
                    .output ?? prompt
            )
        } catch {
            Logger.log(.init(
                error,
                metadata: .init(sender: self)
            ))

            compose(
                body: body,
                prompt: prompt
            )
        }
    }

    private func loggerSessionRecordAttachment(
        at fileURL: URL
    ) -> MailComposer.AttachmentData? {
        guard let loggerSessionRecordData = fileManager.contents(
            atPath: fileURL.path(percentEncoded: false)
        ) else { return nil }

        return .init(
            loggerSessionRecordData,
            fileName: "logger_session_\(fileURL.lastPathComponent)",
            mimeType: "text/plain"
        )
    }

    private func onComposeFinished(
        _ result: Result<MFMailComposeResult, Error>
    ) {
        switch result {
        case let .failure(error):
            Logger.log(
                .init(
                    error,
                    metadata: .init(sender: self)
                ),
                with: .toast
            )

        case let .success(result):
            switch result {
            case .failed:
                Logger.log(
                    .init(metadata: .init(sender: self)),
                    with: .toast
                )

            case .sent:
                Toast.show(.init(
                    .capsule(style: .success),
                    message: Localized(SubsystemStringKey.reportSent).wrappedValue,
                    perpetuation: .ephemeral(.seconds(3))
                ))

            default: ()
            }
        }
    }

    private func reportMetadataAttachment(
        _ error: (any AlertKit.Errorable)? = nil
    ) -> MailComposer.AttachmentData? {
        let leafViewController = uiApplication.keyViewController?.leafViewController

        func attachmentData(
            _ dictionary: [String: String]
        ) -> MailComposer.AttachmentData? {
            do {
                return try .init(
                    jsonEncoder.encode(dictionary),
                    fileName: "metadata.log",
                    mimeType: "application/json"
                )
            } catch {
                Logger.log(.init(
                    error,
                    metadata: .init(sender: self)
                ))

                return nil
            }
        }

        var sections = [
            "build_sku": build.buildSKU,
            "bundle_revision": "\(build.bundleRevision) (\(build.revisionBuildNumber))",
            "bundle_version": "\(build.bundleVersion) (\(build.buildNumber)\(build.milestone.shortString))",
            "connection_status": build.isOnline ? "online" : "offline",
            "device_model": "\(SystemInformation.modelName) (\(SystemInformation.modelCode.lowercased()))",
            "language_code": RuntimeStorage.languageCode,
            "os_version": SystemInformation.osVersion.lowercased(),
            "project_id": build.projectID,
            "timestamp": dateFormatter.string(from: .now),
        ]

        if let leafViewController {
            sections["view_id"] = leafViewController.descriptor
        }

        guard let error else {
            return attachmentData(sections)
        }

        var errorDescription = error.description
        if let descriptor = error.userInfo?[Exception.UserInfo.descriptor.rawValue] as? String,
           let code = error.userInfo?[Exception.UserInfo.errorCode.rawValue] as? String {
            errorDescription = "\(descriptor) (\(code.uppercased()))"
        }

        sections["error_description"] = errorDescription
        sections["error_id"] = error.id

        if let additionalParameters = error.userInfo?
            .filter({ $0.key != "Descriptor" })
            .filter({ $0.key != "ErrorCode" }),
            !additionalParameters.isEmpty {
            sections["error_parameters"] = additionalParameters
                .withCapitalizedKeys
                .description
                .replacingOccurrences(
                    of: "\"",
                    with: "'"
                )
        }

        return attachmentData(sections)
    }
}

/// The dependency key that provides a ``ReportDelegate`` instance.
public enum ReportDelegateDependency: DependencyKey {
    public static func resolve(_ dependencies: DependencyValues) -> ReportDelegate { // swiftformat:disable all
        @MainActorIsolated var reportDelegate = (
            dependencies.alertKitConfig.reportDelegate as? ReportDelegate
        ) ?? .init()
        return reportDelegate // swiftformat:enable all
    }
}

public extension DependencyValues {
    /// The shared ``ReportDelegate`` instance.
    var reportDelegate: ReportDelegate {
        get { self[ReportDelegateDependency.self] }
        set { self[ReportDelegateDependency.self] = newValue }
    }
}
