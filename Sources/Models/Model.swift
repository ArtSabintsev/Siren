//
//  Model.swift
//  Siren
//
//  Created by Arthur Sabintsev on 3/27/19.
//  Copyright © 2019 Sabintsev iOS Projects. All rights reserved.
//

import Foundation

/// The validated and unwrapped `APIModel`.
/// This model is presented to the end user in Siren's completion handler.
public struct Model: Sendable {
    /// The app's App ID.
    public let appID: Int

    /// The release date for the latest version of the app.
    public let currentVersionReleaseDate: String

    /// The minimum version of iOS that the current version of the app requires.
    public let minimumOSVersion: String

    /// The release notes from the latest version of the app.
    public let releaseNotes: String?

    /// The latest version of the app.
    public let version: String
}
