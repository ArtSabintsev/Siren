//
//  SirenTests.swift
//  SirenTests
//
//  Created by Arthur Sabintsev on 6/7/16.
//  Copyright © 2016 Sabintsev iOS Projects. All rights reserved.
//

import XCTest
@testable import Siren

/// Host-app integration smoke tests.
/// Exhaustive unit and localization tests live in the SwiftPM test target (`Tests/SirenTests`).
@MainActor
final class SirenTests: XCTestCase {

    func testSharedDefaults() {
        let siren = Siren.shared
        XCTAssertEqual(siren.apiManager.country, AppStoreCountry.unitedStates)
        XCTAssertNotNil(Bundle.version())
    }
}
