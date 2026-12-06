import Foundation
import XCTest
@testable import Siren

final class SirenCoreTests: XCTestCase {

    override func tearDown() {
        MockURLProtocol.setHandler(nil)
        UserDefaults.storedSkippedVersion = nil
        UserDefaults.alertPresentationDate = nil
        super.tearDown()
    }

    // MARK: - AppStoreCountry

    func testAppStoreCountryEquatableAndHashableAreCaseInsensitive() {
        let lower = AppStoreCountry(code: "us")
        let upper = AppStoreCountry.unitedStates
        let different = AppStoreCountry.japan

        XCTAssertEqual(lower, upper)
        XCTAssertEqual(lower.hashValue, upper.hashValue)
        XCTAssertNotEqual(lower, different)

        let set: Set<AppStoreCountry> = [lower, upper, different]
        XCTAssertEqual(set.count, 2)
    }

    // MARK: - APIManager

    func testAPIManagerDefaultsToUnitedStates() {
        XCTAssertEqual(APIManager.default.country, .unitedStates)
    }

    func testAPIManagerMakeITunesURL() throws {
        let manager = APIManager(country: .japan, language: "ja_jp", bundleID: "com.example.app")
        let url = try manager.makeITunesURL(bundleID: "com.example.app")
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let queryItems = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) })

        XCTAssertEqual(components.scheme, "https")
        XCTAssertEqual(components.host, "itunes.apple.com")
        XCTAssertEqual(components.path, "/lookup")
        XCTAssertEqual(queryItems["bundleId"], "com.example.app")
        XCTAssertEqual(queryItems["country"], "JP")
        XCTAssertEqual(queryItems["lang"], "ja_jp")
    }

    func testAPIManagerMissingOrEmptyBundleIDThrows() async {
        for bundleID in [nil, ""] as [String?] {
            let manager = APIManager(bundleID: bundleID, session: makeMockSession())
            do {
                _ = try await manager.performVersionCheckRequest()
                XCTFail("Expected KnownError.missingBundleID for bundleID=\(String(describing: bundleID))")
            } catch let error as KnownError {
                guard case .missingBundleID = error else {
                    return XCTFail("Unexpected KnownError: \(error)")
                }
            } catch {
                XCTFail("Unexpected error: \(error)")
            }
        }
    }

    func testAPIManagerDecodesValidResponse() async throws {
        let json = """
        {
            "resultCount": 1,
            "results": [{
                "trackId": 42,
                "currentVersionReleaseDate": "2026-01-15T12:00:00Z",
                "minimumOsVersion": "17.0",
                "releaseNotes": "Bug fixes",
                "version": "2.1.0"
            }]
        }
        """
        MockURLProtocol.setHandler { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data(json.utf8))
        }

        let manager = APIManager(bundleID: "com.example.app", session: makeMockSession())
        let model = try await manager.performVersionCheckRequest()
        let first = try XCTUnwrap(model.results.first)
        XCTAssertEqual(first.appID, 42)
        XCTAssertEqual(first.version, "2.1.0")
        XCTAssertEqual(first.minimumOSVersion, "17.0")
        XCTAssertEqual(first.releaseNotes, "Bug fixes")
    }

    func testAPIManagerEmptyResultsThrowsEmptyResultsError() async {
        MockURLProtocol.setHandler { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data(#"{"resultCount":0,"results":[]}"#.utf8))
        }

        let manager = APIManager(bundleID: "com.example.app", session: makeMockSession())
        do {
            _ = try await manager.performVersionCheckRequest()
            XCTFail("Expected appStoreDataRetrievalEmptyResults")
        } catch let error as KnownError {
            guard case .appStoreDataRetrievalEmptyResults = error else {
                return XCTFail("Unexpected KnownError: \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testAPIManagerInvalidJSONThrowsParsingFailure() async {
        MockURLProtocol.setHandler { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data("not json".utf8))
        }

        let manager = APIManager(bundleID: "com.example.app", session: makeMockSession())
        do {
            _ = try await manager.performVersionCheckRequest()
            XCTFail("Expected appStoreJSONParsingFailure")
        } catch let error as KnownError {
            guard case .appStoreJSONParsingFailure = error else {
                return XCTFail("Unexpected KnownError: \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testAPIManagerHTTPErrorThrowsRetrievalFailure() async {
        MockURLProtocol.setHandler { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 503, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }

        let manager = APIManager(bundleID: "com.example.app", session: makeMockSession())
        do {
            _ = try await manager.performVersionCheckRequest()
            XCTFail("Expected appStoreDataRetrievalFailure")
        } catch let error as KnownError {
            guard case .appStoreDataRetrievalFailure(let underlying) = error else {
                return XCTFail("Unexpected KnownError: \(error)")
            }
            XCTAssertEqual((underlying as NSError?)?.code, 503)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    // MARK: - Date.days(since:)

    func testDateDaysSinceISO8601Strings() throws {
        let baseDate = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -3, to: Date()))
        let threeDaysAgo = baseDate.addingTimeInterval(-60)
        let standardFormatter = Date.ISO8601FormatStyle()
        let fractionalFormatter = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

        XCTAssertEqual(Date.days(since: standardFormatter.format(threeDaysAgo)), 3)
        XCTAssertEqual(Date.days(since: fractionalFormatter.format(threeDaysAgo)), 3)
        XCTAssertNotNil(Date.days(since: "2026-01-15T12:00:00+00:00"))
        XCTAssertNil(Date.days(since: "not-a-date"))
        XCTAssertNil(Date.days(since: ""))
    }

    // MARK: - UserDefaults Legacy Key Migration

    func testUserDefaultsLegacyKeyFallbackAndCleanup() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: "com.sabintsev.siren.StoredSkippedVersion")
        defaults.set("1.2.3", forKey: "StoredSkippedVersion")

        XCTAssertEqual(UserDefaults.storedSkippedVersion, "1.2.3")

        UserDefaults.storedSkippedVersion = nil
        XCTAssertNil(UserDefaults.storedSkippedVersion)
        XCTAssertNil(defaults.string(forKey: "StoredSkippedVersion"))

        let date = Date(timeIntervalSince1970: 1_700_000_000)
        defaults.removeObject(forKey: "com.sabintsev.siren.StoredVersionCheckDate")
        defaults.set(date, forKey: "StoredVersionCheckDate")

        XCTAssertEqual(UserDefaults.alertPresentationDate, date)

        UserDefaults.alertPresentationDate = nil
        XCTAssertNil(UserDefaults.alertPresentationDate)
        XCTAssertNil(defaults.object(forKey: "StoredVersionCheckDate"))
    }

    // MARK: - KnownError

    func testKnownErrorDescriptionsSurviveTypeErasure() {
        let sampleError = NSError(domain: "Test", code: 1)
        let errors: [KnownError] = [
            .appStoreAppIDFailure,
            .appStoreDataRetrievalEmptyResults,
            .appStoreDataRetrievalFailure(underlyingError: nil),
            .appStoreDataRetrievalFailure(underlyingError: sampleError),
            .appStoreJSONParsingFailure(underlyingError: sampleError),
            .appStoreOSVersionUnsupported,
            .appStoreVersionArrayFailure,
            .currentVersionReleaseDate,
            .malformedURL,
            .missingBundleID,
            .noUpdateAvailable,
            .recentlyPrompted,
            .releasedTooSoon(daysSinceRelease: 0, releasedForDays: 1),
            .skipVersionUpdate(installedVersion: "1.0.0", appStoreVersion: "2.0.0")
        ]

        for knownError in errors {
            let erased: Error = knownError
            XCTAssertTrue(
                erased.localizedDescription.hasPrefix("[Siren Error]"),
                "Unexpected description: \(erased.localizedDescription)"
            )
        }
    }

    // MARK: - Helpers

    private func makeMockSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: configuration)
    }
}

private final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    typealias Handler = @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)

    private static let lock = NSLock()
    private nonisolated(unsafe) static var handler: Handler?

    static func setHandler(_ newHandler: Handler?) {
        lock.lock()
        handler = newHandler
        lock.unlock()
    }

    override static func canInit(with request: URLRequest) -> Bool {
        true
    }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        Self.lock.lock()
        let currentHandler = Self.handler
        Self.lock.unlock()

        guard let currentHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }

        do {
            let (response, data) = try currentHandler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
