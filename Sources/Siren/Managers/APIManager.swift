//
//  APIManager.swift
//  Siren
//
//  Created by Arthur Sabintsev on 11/24/18.
//  Copyright © 2018 Sabintsev iOS Projects. All rights reserved.
//

import Foundation

/// APIManager for Siren
public struct APIManager: Sendable {
    /// Constants used in the `APIManager`.
    private enum Constants {
        /// Constant for the `bundleId` parameter in the iTunes Lookup API request.
        static let bundleID = "bundleId"
        /// Constant for the `country` parameter in the iTunes Lookup API request.
        static let country = "country"
        /// Constant for the `lang` parameter in the iTunes Lookup API request.
        static let language = "lang"
        /// Constant for the `entity` parameter in the iTunes Lookup API request.
        static let entity = "entity"
        /// Constant for the `entity` parameter value when performing a tvOS iTunes Lookup API request.
        static let tvSoftware = "tvSoftware"
    }

    /// The Bundle ID for your application. Defaults to `Bundle.main.bundleIdentifier`.
    let bundleID: String?

    /// The region or country of an App Store in which the app is available.
    let country: AppStoreCountry

    /// The language for the localization of App Store responses.
    let language: String?

    /// The `URLSession` used to execute iTunes Lookup API requests.
    private let session: URLSession

    /// Initializes `APIManager` to the region or country of an App Store in which the app is available.
    /// By default, all version check requests are performed against the US App Store and the language of the copy/text is returned in English.
    ///
    /// - Parameters:
    ///   - country: The country for the App Store in which the app is available.
    ///   - language: The locale to use for the App Store notes. The default result the API returns is equivalent to passing "en_us", so passing `nil` is equivalent to passing "en_us".
    ///   - bundleID: The bundleID for your app. Defaults to `Bundle.main.bundleIdentifier`. Passing `nil` or an empty string will throw a `missingBundleID` error.
    public init(country: AppStoreCountry = .unitedStates, language: String? = nil, bundleID: String? = Bundle.main.bundleIdentifier) {
        self.init(country: country, language: language, bundleID: bundleID, session: .shared)
    }

    /// Internal initializer allowing `URLSession` injection for testing.
    init(country: AppStoreCountry = .unitedStates,
         language: String? = nil,
         bundleID: String? = Bundle.main.bundleIdentifier,
         session: URLSession) {
        self.country = country
        self.language = language
        self.bundleID = bundleID
        self.session = session
    }

    /// The default `APIManager`.
    ///
    /// The version check is performed against the US App Store.
    public static let `default` = APIManager()
}

extension APIManager {
    /// Convenience initializer that initializes `APIManager` to the region or country of an App Store in which the app is available.
    /// If nil, version check requests are performed against the US App Store.
    ///
    /// - Parameter countryCode: The raw country code for the App Store in which the app is available.
    public init(countryCode: String?) {
        self.init(country: .init(code: countryCode))
    }

    /// Creates and performs a URLRequest against the iTunes Lookup API.
    ///
    /// - Returns: The decoded JSON as an instance of `APIModel`.
    func performVersionCheckRequest() async throws -> APIModel {
        guard let bundleID, !bundleID.isEmpty else {
            throw KnownError.missingBundleID
        }

        let url = try makeITunesURL(bundleID: bundleID)
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 30)
        let (data, response) = try await session.data(for: request)
        return try processVersionCheckResults(withData: data, response: response)
    }

    /// Parses and maps the results from the iTunes Lookup API request.
    ///
    /// - Parameters:
    ///   - data: The JSON data returned from the request.
    ///   - response: The response metadata returned from the request.
    private func processVersionCheckResults(withData data: Data, response: URLResponse) throws -> APIModel {
        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            let statusError = NSError(
                domain: "Siren",
                code: httpResponse.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "iTunes Lookup API returned HTTP \(httpResponse.statusCode)."]
            )
            throw KnownError.appStoreDataRetrievalFailure(underlyingError: statusError)
        }

        let apiModel: APIModel
        do {
            apiModel = try JSONDecoder().decode(APIModel.self, from: data)
        } catch {
            throw KnownError.appStoreJSONParsingFailure(underlyingError: error)
        }

        guard !apiModel.results.isEmpty else {
            throw KnownError.appStoreDataRetrievalEmptyResults
        }

        return apiModel
    }

    /// Creates the URL that points to the iTunes Lookup API.
    ///
    /// - Parameter bundleID: The non-empty bundle identifier for the app.
    /// - Returns: The iTunes Lookup API URL.
    /// - Throws: An error if the URL cannot be created.
    func makeITunesURL(bundleID: String) throws -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "itunes.apple.com"
        components.path = "/lookup"

        var items: [URLQueryItem] = [URLQueryItem(name: Constants.bundleID, value: bundleID)]

        #if os(tvOS)
        let tvOSQueryItem = URLQueryItem(name: Constants.entity, value: Constants.tvSoftware)
        items.append(tvOSQueryItem)
        #endif

        if let countryCode = country.code {
            let item = URLQueryItem(name: Constants.country, value: countryCode)
            items.append(item)
        }

        if let language = language {
            let item = URLQueryItem(name: Constants.language, value: language)
            items.append(item)
        }

        components.queryItems = items

        guard let url = components.url, !url.absoluteString.isEmpty else {
            throw KnownError.malformedURL
        }

        return url
    }
}
