//
//  Siren.swift
//  Siren
//
//  Created by Arthur Sabintsev on 1/3/15.
//  Copyright (c) 2015 Sabintsev iOS Projects. All rights reserved.
//

import UIKit

/// The Siren Class.
@MainActor
public final class Siren: NSObject {
    /// Return results or errors obtained from performing a version check with Siren.
    public typealias ResultsHandler = @MainActor @Sendable (Result<UpdateResults, KnownError>) -> Void

    /// The Siren singleton. The main point of entry to the Siren library.
    public static let shared = Siren()

    /// The manager that controls the App Store API that is
    /// used to fetch the latest version of the app.
    ///
    /// Defaults to the US App Store.
    public lazy var apiManager: APIManager = .default

    /// The manager that controls the update alert's string localization and tint color.
    ///
    /// Defaults the string's language localization to the user's device localization.
    public lazy var presentationManager: PresentationManager = .default

    /// The manager that controls the type of alert that should be displayed
    /// and how often an alert should be displayed depending on the type
    /// of update that is available relative to the installed version of the app
    /// (e.g., different rules for major, minor, patch and revision updates can be used).
    ///
    /// Defaults to performing a version check once a day with an alert that allows
    /// the user to skip updating the app until the next time the app becomes active or
    /// skipping the update all together until another version is released.
    public lazy var rulesManager: RulesManager = .default

    /// The current installed version of your app.
    lazy var currentInstalledVersion: String? = Bundle.version()

    /// The retained `NotificationCenter` observer that listens for `UIApplication.didBecomeActiveNotification` notifications.
    nonisolated(unsafe) var applicationDidBecomeActiveObserver: NSObjectProtocol?

    /// The retained `NotificationCenter` observer that listens for `UIApplication.willResignActiveNotification` notifications.
    nonisolated(unsafe) var applicationWillResignActiveObserver: NSObjectProtocol?

    /// The retained `NotificationCenter` observer that listens for `UIApplication.didEnterBackgroundNotification` notifications.
    nonisolated(unsafe) var applicationDidEnterBackgroundObserver: NSObjectProtocol?

    /// Tracks the currently scheduled or in-flight version check task so overlapping
    /// foreground/on-demand checks and resign-active transitions cancel prior work cleanly.
    private nonisolated(unsafe) var versionCheckTask: Task<Void, Never>?

    /// The minimal amount of time needed before calling the update notification
    /// after entering the app from a notification.
    private let foregroundCheckDelay: Duration = .milliseconds(20)

    /// The App Store's unique identifier for an app.
    private var appID: Int?

    /// The completion handler used to return the results or errors returned by Siren.
    private var resultsHandler: ResultsHandler?

    /// The deinitialization method that clears out all observers and pending tasks.
    deinit {
        versionCheckTask?.cancel()
        if let observer = applicationDidBecomeActiveObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = applicationWillResignActiveObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = applicationDidEnterBackgroundObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}

// MARK: - Public API Interface

public extension Siren {
    /// This method executes the Siren version checking and alert presentation flow.
    ///
    /// Must be called on the main actor. Calls from a background thread (e.g., from
    /// Swift 5 callers) are bounced to the main actor. In `.onForeground` mode a check
    /// also runs immediately if the app is already active, so late `wail()` calls
    /// (post-onboarding, feature flags, SwiftUI) are not deferred until the
    /// next background/foreground cycle.
    ///
    /// - Parameters:
    ///   - performCheck: Defines how the version check flow is entered. Defaults to `.onForeground`.
    ///   - handler: Returns the metadata around a successful version check and interaction with the update modal or it returns nil.
    func wail(performCheck: PerformCheck = .onForeground,
              completion handler: ResultsHandler? = nil) {
        if !Thread.isMainThread {
            Task { @MainActor [weak self] in
                self?.wail(performCheck: performCheck, completion: handler)
            }
            return
        }

        resultsHandler = handler

        switch performCheck {
        case .onDemand:
            removeForegroundObservers()
            startVersionCheckFlow()
        case .onForeground:
            addForegroundObservers()
            // `didBecomeActive` will not fire again if `wail()` is called after
            // the app is already active (lazy setup, post-onboarding, SwiftUI).
            // On a cold launch from `didFinishLaunching` the state is still
            // `.inactive` and the observer handles the first check.
            if UIApplication.shared.applicationState == .active {
                startVersionCheckFlow()
            }
        }

        // Add background app state change observers.
        addBackgroundObservers()
    }

    /// Launches the App Store when the user taps the `Update` button in the `UIAlertController` modal.
    ///
    /// This function is marked `public` as a convenience for those developers who decide to build a custom alert modal
    /// instead of using Siren's prebuilt update alert.
    func launchAppStore() {
        if !Thread.isMainThread {
            Task { @MainActor [weak self] in
                self?.launchAppStore()
            }
            return
        }

        guard let appID = appID,
              let url = URL(string: "https://apps.apple.com/app/id\(appID)") else {
            resultsHandler?(.failure(.malformedURL))
            return
        }

        // tvOS cannot open HTTPS App Store product URLs (no browser, no
        // matching product deep-link). Tapping "Update" dismisses the alert
        // so the caller's `resultsHandler` can display custom instructions;
        // a `.force` alert will re-present on the next foreground transition.
        #if os(tvOS)
        _ = url
        return
        #else
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
        #endif
    }
}

// MARK: - Version Check and Alert Presentation Flow

private extension Siren {
    /// Initiates the version checking flow, cancelling any prior pending or in-flight check.
    func startVersionCheckFlow() {
        versionCheckTask?.cancel()
        versionCheckTask = Task { [weak self] in
            await self?.performVersionCheck()
        }
    }

    /// Schedules a delayed foreground version check, cancelling any pending or in-flight check first.
    func scheduleForegroundVersionCheck() {
        let delay = foregroundCheckDelay
        versionCheckTask?.cancel()
        versionCheckTask = Task { [weak self] in
            do {
                try await Task.sleep(for: delay)
            } catch {
                return
            }
            await self?.performVersionCheck()
        }
    }

    /// Initiates the version check request.
    func performVersionCheck() async {
        do {
            let apiModel = try await apiManager.performVersionCheckRequest()
            guard !Task.isCancelled else { return }
            validate(apiModel: apiModel)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            let knownError = error as? KnownError ?? .appStoreDataRetrievalFailure(underlyingError: error)
            resultsHandler?(.failure(knownError))
        }
    }

    /// Validates the parsed and mapped iTunes Lookup Model
    /// to guarantee all the relevant data was returned before
    /// attempting to present an alert.
    ///
    /// - Parameter apiModel: The iTunes Lookup Model.
    func validate(apiModel: APIModel) {
        // Check if the latest version is compatible with current device's OS version.
        guard DataParser.isUpdateCompatibleWithDeviceOS(for: apiModel) else {
            resultsHandler?(.failure(.appStoreOSVersionUnsupported))
            return
        }

        guard let results = apiModel.results.first else {
            resultsHandler?(.failure(.appStoreDataRetrievalEmptyResults))
            return
        }

        let appID = results.appID
        self.appID = appID

        let currentAppStoreVersion = results.version

        // Check if the App Store version is newer than the currently installed version.
        guard DataParser.isAppStoreVersionNewer(installedVersion: currentInstalledVersion,
                                                appStoreVersion: currentAppStoreVersion) else {
            resultsHandler?(.failure(.noUpdateAvailable))
            return
        }

        // Check the release date of the current version.
        let currentVersionReleaseDate = results.currentVersionReleaseDate
        guard let daysSinceRelease = Date.days(since: currentVersionReleaseDate) else {
            resultsHandler?(.failure(.currentVersionReleaseDate))
            return
        }

        // Check if application has been released for the amount of days defined by the app consuming Siren.
        guard daysSinceRelease >= rulesManager.releasedForDays else {
            resultsHandler?(.failure(.releasedTooSoon(daysSinceRelease: daysSinceRelease,
                                                      releasedForDays: rulesManager.releasedForDays)))
            return
        }

        let model = Model(appID: appID,
                          currentVersionReleaseDate: currentVersionReleaseDate,
                          minimumOSVersion: results.minimumOSVersion,
                          releaseNotes: results.releaseNotes,
                          version: currentAppStoreVersion)

        determineIfAlertPresentationRulesAreSatisfied(forCurrentAppStoreVersion: currentAppStoreVersion, andModel: model)
    }

    /// Determines if the update alert can be presented based on the
    /// rules set in the `RulesManager` and the skip version settings.
    ///
    /// - Parameters:
    ///   - currentAppStoreVersion: The current version of the app in the App Store.
    ///   - model: The iTunes Lookup Model.
    func determineIfAlertPresentationRulesAreSatisfied(forCurrentAppStoreVersion currentAppStoreVersion: String, andModel model: Model) {
        let updateType = DataParser.parseForUpdate(forInstalledVersion: currentInstalledVersion,
                                                   andAppStoreVersion: currentAppStoreVersion)
        do {
            let rules = try rulesManager.loadRulesForUpdateType(updateType)

            // Did the user:
            // - request to skip being prompted with version update alerts for a specific version
            // - and is the latest App Store update the same version that was requested
            // - and app is not forcing updates?
            if let previouslySkippedVersion = UserDefaults.storedSkippedVersion,
               let currentInstalledVersion = currentInstalledVersion,
               !currentAppStoreVersion.isEmpty,
               currentAppStoreVersion == previouslySkippedVersion,
               rules.alertType != .force {
                resultsHandler?(.failure(.skipVersionUpdate(installedVersion: currentInstalledVersion,
                                                            appStoreVersion: currentAppStoreVersion)))
                return
            }

            // `.force` must re-present even inside the frequency window.
            // Otherwise Control Center / a phone call / `didEnterBackground`
            // (all of which tear the alert down) plus a recorded presentation
            // date permanently defeats a "mandatory" update until the window
            // expires — and forever in `.onDemand` mode.
            if rules.frequency == .immediately || rules.alertType == .force {
                presentAlert(withRules: rules, forCurrentAppStoreVersion: currentAppStoreVersion, model: model, andUpdateType: updateType)
            } else {
                guard let alertPresentationDate = UserDefaults.alertPresentationDate else {
                    presentAlert(withRules: rules, forCurrentAppStoreVersion: currentAppStoreVersion, model: model, andUpdateType: updateType)
                    return
                }
                if Date.days(since: alertPresentationDate) >= rules.frequency.rawValue {
                    presentAlert(withRules: rules, forCurrentAppStoreVersion: currentAppStoreVersion, model: model, andUpdateType: updateType)
                } else {
                    resultsHandler?(.failure(.recentlyPrompted))
                }
            }
        } catch let error as KnownError {
            resultsHandler?(.failure(error))
        } catch { // This path should never be entered, but this silences an error.
            resultsHandler?(.failure(.noUpdateAvailable))
        }
    }

    /// Presents the update alert to the end user.
    /// Upon tapping a value on the alert view, a completion handler will return all relevant metadata to the app.
    ///
    /// - Parameters:
    ///   - rules: The rules for how to present the alert.
    ///   - currentAppStoreVersion: The current version of the app in the App Store.
    ///   - model: The iTunes Lookup Model.
    ///   - updateType: The type of update that is available based on the version found in the App Store.
    func presentAlert(withRules rules: Rules,
                      forCurrentAppStoreVersion currentAppStoreVersion: String,
                      model: Model,
                      andUpdateType updateType: RulesManager.UpdateType) {
        presentationManager.presentAlert(withRules: rules, forCurrentAppStoreVersion: currentAppStoreVersion) { [weak self] alertAction, currentAppStoreVersion in
            guard let self else { return }
            self.processAlertAction(alertAction: alertAction, currentAppStoreVersion: currentAppStoreVersion)

            let results = UpdateResults(alertAction: alertAction,
                                        localization: self.presentationManager.localization,
                                        model: model,
                                        updateType: updateType)
            self.resultsHandler?(.success(results))
        }
    }

    func processAlertAction(alertAction: AlertAction, currentAppStoreVersion: String?) {
        switch alertAction {
        case .appStore:
            launchAppStore()
        case .skip:
            guard let currentAppStoreVersion else { return }
            UserDefaults.storedSkippedVersion = currentAppStoreVersion
        default:
            break
        }
    }
}

// MARK: - Add Observers

private extension Siren {
    /// Adds an observer that listens for app launching/relaunching.
    func addForegroundObservers() {
        guard applicationDidBecomeActiveObserver == nil else { return }
        applicationDidBecomeActiveObserver = NotificationCenter
            .default
            .addObserver(forName: UIApplication.didBecomeActiveNotification,
                         object: nil,
                         queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.scheduleForegroundVersionCheck()
                }
            }
    }

    /// Adds an observer that listens for when the user enters the app switcher
    /// and when the app is sent to the background.
    func addBackgroundObservers() {
        if applicationWillResignActiveObserver == nil {
            applicationWillResignActiveObserver = NotificationCenter
                .default
                .addObserver(forName: UIApplication.willResignActiveNotification,
                             object: nil,
                             queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        self.versionCheckTask?.cancel()
                        self.versionCheckTask = nil
                        // Keep a force-update alert on screen across
                        // Control Center / Notification Center / incoming
                        // calls. A full background still tears it down
                        // via `didEnterBackground` (see below).
                        if !self.presentationManager.isPresentingForceAlert {
                            self.presentationManager.cleanUp()
                        }
                    }
                }
        }

        if applicationDidEnterBackgroundObserver == nil {
            applicationDidEnterBackgroundObserver = NotificationCenter
                .default
                .addObserver(forName: UIApplication.didEnterBackgroundNotification,
                             object: nil,
                             queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.presentationManager.cleanUp()
                    }
                }
        }
    }
}

// MARK: - Remove Observers

private extension Siren {
    /// Removes the observer that listens for app launching/relaunching.
    func removeForegroundObservers() {
        versionCheckTask?.cancel()
        versionCheckTask = nil
        if let observer = applicationDidBecomeActiveObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        applicationDidBecomeActiveObserver = nil
    }
}
