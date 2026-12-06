//
//  PresentationManager.swift
//  Siren
//
//  Created by Arthur Sabintsev on 12/6/17.
//  Copyright © 2017 Sabintsev iOS Projects. All rights reserved.
//

import UIKit

/// PresentationManager for Siren
@MainActor
public class PresentationManager {
    /// Return results or errors obtained from performing a version check with Siren.
    typealias CompletionHandler = @MainActor @Sendable (AlertAction, String?) -> Void

    /// The localization data structure that will be used to construct localized strings for the update alert.
    let localization: Localization

    /// The tint color of the `UIAlertController` buttons.
    let tintColor: UIColor?

    /// The descriptive update message of the `UIAlertController`.
    let alertMessage: String

    /// The main message of the `UIAlertController`.
    let alertTitle: String

    /// The "Next time" button text of the `UIAlertController`.
    let nextTimeButtonTitle: String

    /// The "Skip this version" button text of the `UIAlertController`.
    let skipButtonTitle: String

    /// The "Update" button text of the `UIAlertController`.
    let updateButtonTitle: String

    /// The instance of the `UIAlertController` used to present the update alert.
    var alertController: UIAlertController?

    /// The `UIWindow` instance that presents the `SirenViewController`.
    ///
    /// Created on demand for each presentation so that a launch-time failure
    /// to find a foreground scene does not permanently prevent alerts from showing.
    private var updaterWindow: UIWindow?

    /// The alert type of the currently presented (or just-presented) update alert.
    /// Used to keep a `.force` alert on screen across resign-active events.
    private var currentAlertType: Rules.AlertType?

    /// Whether a force-update alert is currently on screen.
    var isPresentingForceAlert: Bool {
        currentAlertType == .force && updaterWindow != nil && updaterWindow?.isHidden == false
    }

    /// `PresentationManager`'s public initializer.
    ///
    /// - Parameters:
    ///     - tintColor: The alert's tintColor. Setting this to `nil` defaults to the system default color.
    ///     - appName: The name of the app (overrides the default/bundled name).
    ///     - alertTitle: The title field of the `UIAlertController`.
    ///     - alertMessage: The `message` field of the `UIAlertController`.
    ///     - updateButtonTitle: The `title` field of the Update Button `UIAlertAction`.
    ///     - nextTimeButtonTitle: The `title` field of the Next Time Button `UIAlertAction`.
    ///     - skipButtonTitle: The `title` field of the Skip Button `UIAlertAction`.
    ///     - forceLanguage: The language to which the alert should be set. If `nil`, it falls back to the device's preferred locale.
    public init(alertTintColor tintColor: UIColor? = nil,
                appName: String? = nil,
                alertTitle: String = AlertConstants.alertTitle,
                alertMessage: String = AlertConstants.alertMessage,
                updateButtonTitle: String = AlertConstants.updateButtonTitle,
                nextTimeButtonTitle: String = AlertConstants.nextTimeButtonTitle,
                skipButtonTitle: String = AlertConstants.skipButtonTitle,
                forceLanguageLocalization forceLanguage: Localization.Language? = nil) {
        self.alertTitle = alertTitle
        self.alertMessage = alertMessage
        self.localization = Localization(appName: appName, andForceLanguageLocalization: forceLanguage)
        self.nextTimeButtonTitle = nextTimeButtonTitle
        self.updateButtonTitle = updateButtonTitle
        self.skipButtonTitle = skipButtonTitle
        self.tintColor = tintColor
    }

    /// The default `PresentationManager`.
    ///
    /// By default:
    /// - There is no tint color (defaults to Apple's system `blue` color.)
    /// - The name of the app is equal to the name that appears in `Info.plist`.
    /// - The strings are all set to that of the user's device localization (if supported) or it falls back to English.
    public static let `default` = PresentationManager()
}

// MARK: - Alert Lifecycle

extension PresentationManager {

    /// Constructs the localized update alert `UIAlertController` object.
    ///
    /// - Parameters:
    ///   - rules: The rules that are used to define the type of alert that should be presented.
    ///   - currentAppStoreVersion: The current version of the app in the App Store.
    ///   - handler: The completion handler that returns an `AlertAction` depending on the type of action the end-user took.
    func presentAlert(withRules rules: Rules,
                      forCurrentAppStoreVersion currentAppStoreVersion: String,
                      completion handler: CompletionHandler?) {
        // If an update alert is already on screen, leave it in place
        // rather than tearing it down and replacing it.
        if let updaterWindow = updaterWindow, !updaterWindow.isHidden {
            return
        }

        // If the alertType is .none, an alert is not presented, but the
        // presentation date is still recorded so that custom alerts driven
        // by the results handler respect the update prompt frequency rules.
        if rules.alertType == .none {
            UserDefaults.alertPresentationDate = Date()
            handler?(.unknown, nil)
            return
        }

        // The window is created per presentation so that it is always
        // attached to the currently foregrounded scene.
        guard let window = updaterWindow ?? createWindow() else { return }
        updaterWindow = window
        currentAlertType = rules.alertType

        let alertController = makeAlertController(forRules: rules,
                                                  currentAppStoreVersion: currentAppStoreVersion,
                                                  completion: handler)
        self.alertController = alertController

        // The presentation date is only recorded once the alert is actually shown,
        // so that a failed presentation does not suppress the next opportunity.
        UserDefaults.alertPresentationDate = Date()
        alertController.show(window: window)
    }

    /// Builds and configures the `UIAlertController` for the given update rules.
    private func makeAlertController(forRules rules: Rules,
                                     currentAppStoreVersion: String,
                                     completion handler: CompletionHandler?) -> UIAlertController {
        let resolvedTitle = alertTitle == AlertConstants.alertTitle
            ? localization.alertTitle()
            : alertTitle
        let resolvedMessage = alertMessage == AlertConstants.alertMessage
            ? localization.alertMessage(forCurrentAppStoreVersion: currentAppStoreVersion)
            : alertMessage

        let alertController = UIAlertController(title: resolvedTitle,
                                                message: resolvedMessage,
                                                preferredStyle: .alert)
        if let tintColor {
            alertController.view.tintColor = tintColor
        }

        switch rules.alertType {
        case .force:
            alertController.addAction(updateAlertAction(completion: handler))
        case .option:
            alertController.addAction(nextTimeAlertAction(completion: handler))
            alertController.addAction(updateAlertAction(completion: handler))
        case .skip:
            alertController.addAction(updateAlertAction(completion: handler))
            alertController.addAction(nextTimeAlertAction(completion: handler))
            alertController.addAction(skipAlertAction(forCurrentAppStoreVersion: currentAppStoreVersion, completion: handler))
        case .none:
            break
        }

        return alertController
    }

    /// Dismisses the update alert and releases the `alertController` and `updaterWindow`.
    func cleanUp() {
        if let alertController,
           !alertController.isBeingDismissed,
           alertController.presentingViewController != nil {
            alertController.dismiss(animated: false, completion: nil)
        }
        if let updaterWindow {
            updaterWindow.isHidden = true
            updaterWindow.resignKey()
            updaterWindow.rootViewController = nil
        }
        alertController = nil
        updaterWindow = nil
        currentAlertType = nil
    }
}

// MARK: - Alert Actions

private extension PresentationManager {

    /// The `UIAlertAction` that is executed when the `Update` option is selected.
    ///
    /// - Parameter handler: The completion handler that returns the `.appStore` option.
    /// - Returns: The `Update` alert action.
    func updateAlertAction(completion handler: CompletionHandler?) -> UIAlertAction {
        let title: String
        if updateButtonTitle == AlertConstants.updateButtonTitle {
            title = localization.updateButtonTitle()
        } else {
            title = updateButtonTitle
        }

        return UIAlertAction(title: title, style: .default) { [weak self] _ in
            self?.cleanUp()
            handler?(.appStore, nil)
        }
    }

    /// The `UIAlertAction` that is executed when the `Next time` option is selected.
    ///
    /// - Parameter handler: The completion handler that returns the `.nextTime` option.
    /// - Returns: The `Next time` alert action.
    func nextTimeAlertAction(completion handler: CompletionHandler?) -> UIAlertAction {
        let title: String
        if nextTimeButtonTitle == AlertConstants.nextTimeButtonTitle {
            title = localization.nextTimeButtonTitle()
        } else {
            title = nextTimeButtonTitle
        }

        return UIAlertAction(title: title, style: .default) { [weak self] _ in
            self?.cleanUp()
            handler?(.nextTime, nil)
        }
    }

    /// The `UIAlertAction` that is executed when the `Skip this version` option is selected.
    ///
    /// - Parameters:
    ///   - currentAppStoreVersion: The current version of the app in the App Store.
    ///   - handler: The completion handler that returns the `.skip` option.
    /// - Returns: The `Skip this version` alert action.
    func skipAlertAction(forCurrentAppStoreVersion currentAppStoreVersion: String, completion handler: CompletionHandler?) -> UIAlertAction {
        let title: String
        if skipButtonTitle == AlertConstants.skipButtonTitle {
            title = localization.skipButtonTitle()
        } else {
            title = skipButtonTitle
        }

        return UIAlertAction(title: title, style: .default) { [weak self] _ in
            self?.cleanUp()
            handler?(.skip, currentAppStoreVersion)
        }
    }
}

// MARK: - Helpers

private extension PresentationManager {
    func createWindow() -> UIWindow? {
        guard let windowScene = getFirstForegroundScene() else { return nil }

        let window = UIWindow(windowScene: windowScene)
        window.windowLevel = UIWindow.Level.alert + 1
        window.rootViewController = SirenViewController()

        return window
    }

    func getFirstForegroundScene() -> UIWindowScene? {
        // Filter to primary application window scenes first. `connectedScenes` is an
        // unordered Set that can include CarPlay or external display scenes; matching
        // by activation state alone can pick a non-application scene.
        let windowScenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.session.role == .windowApplication }
        if let windowActiveScene = windowScenes.first(where: { $0.activationState == .foregroundActive }) {
            return windowActiveScene
        } else if let windowInactiveScene = windowScenes.first(where: { $0.activationState == .foregroundInactive }) {
            return windowInactiveScene
        } else {
            return nil
        }
    }
}

/// `UIViewController` subclass used as the root view controller of Siren's alert window.
private final class SirenViewController: UIViewController {}
