//
//  BundleExtension.swift
//  Siren
//
//  Created by Arthur Sabintsev on 3/17/17.
//  Copyright © 2017 Sabintsev iOS Projects. All rights reserved.
//

import Foundation

// `Bundle` Extension for Siren.
extension Bundle {
    /// Constants used in the `Bundle` extension.
    private enum Constants {
        /// Constant for the `.bundle` file extension.
        static let bundleExtension = "bundle"
        /// Constant for `CFBundleDisplayName`.
        static let displayName = "CFBundleDisplayName"
        /// Constant for the default US English localization.
        static let englishLocalization = "en"
        /// Constant for the project file extension.
        static let projectExtension = "lproj"
        /// Constant for `CFBundleShortVersionString`.
        static let shortVersionString = "CFBundleShortVersionString"
        /// Constant for the localization table.
        static let table = "SirenLocalizable"
    }

    /// Fetches the current version of the app.
    ///
    /// - Returns: The current installed version of the app.
    static func version() -> String? {
        return Bundle.main.object(forInfoDictionaryKey: Constants.shortVersionString) as? String
    }

    /// Returns the localized string for a given default string.
    ///
    /// By default, the English language localization is used.
    /// If the device's localization is set to another locale, that locale's language is used if it's supported by Siren.
    /// If `forcedLanguage` is set, the chosen language is shown for all devices, irrespective of their device's localization.
    ///
    /// - Parameters:
    ///   - key: The default string used to search the localization table for a specific translation.
    ///   - forcedLanguage: Optional language override that forces Siren to use a specific localization.
    /// - Returns: The localized string for a given key.
    static func localizedString(forKey key: String, andForceLocalization forcedLanguage: Localization.Language?) -> String {
        guard let bundlePath = sirenBundlePath(),
              let sirenBundle = Bundle(path: bundlePath) else {
            return key
        }

        if let forcedLanguage,
           let forcedPath = sirenBundle.path(forResource: forcedLanguage.rawValue, ofType: Constants.projectExtension) {
            return Bundle(path: forcedPath)?.localizedString(forKey: key, value: key, table: Constants.table) ?? key
        }

        if let appLanguage = appPreferredLocalization(in: sirenBundle),
           let appPath = sirenBundle.path(forResource: appLanguage, ofType: Constants.projectExtension) {
            return Bundle(path: appPath)?.localizedString(forKey: key, value: key, table: Constants.table) ?? key
        }

        return sirenBundle.localizedString(forKey: key, value: key, table: Constants.table)
    }

    /// The appropriate name for the app to be displayed in the update alert.
    ///
    /// Siren checks `CFBundleDisplayName` first. It then falls back
    /// to `kCFBundleNameKey` and ultimately to an empty string
    /// if the aforementioned values are nil.
    ///
    /// - Returns: The name of the app.
    static func bestMatchingAppName() -> String {
        let bundleDisplayName = Bundle.main.object(forInfoDictionaryKey: Constants.displayName) as? String
        let bundleName = Bundle.main.object(forInfoDictionaryKey: kCFBundleNameKey as String) as? String

        return bundleDisplayName ?? bundleName ?? ""
    }
}

private extension Bundle {
    /// The path to Siren's localization `Bundle`.
    ///
    /// - Returns: The bundle's path or `nil`.
    static func sirenBundlePath() -> String? {
        #if SWIFT_PACKAGE
        return Bundle.module.path(forResource: "\(Siren.self)", ofType: Constants.bundleExtension)
        #else
        return Bundle(for: Siren.self).path(forResource: "\(Siren.self)", ofType: Constants.bundleExtension)
        #endif
    }

    /// Matches the host app's preferred localization against Siren's bundled localizations
    /// (including region-qualified codes such as `pt-BR`, `es-MX`, or `nb`).
    ///
    /// - Parameter sirenBundle: Siren's resource bundle.
    /// - Returns: The matching `.lproj` identifier inside `sirenBundle`, or `nil` to fall back to bundle resolution.
    static func appPreferredLocalization(in sirenBundle: Bundle) -> String? {
        guard let preferredLocalization = Bundle.main.preferredLocalizations.first,
              preferredLocalization != Constants.englishLocalization else {
            return nil
        }

        let matched = Bundle.preferredLocalizations(
            from: sirenBundle.localizations,
            forPreferences: [preferredLocalization]
        ).first

        return matched == Constants.englishLocalization ? nil : matched
    }
}
