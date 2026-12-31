import XCTest
@testable import SerpApi

final class SerpApiTests: XCTestCase {
    
    /// `SERPAPI_API_KEY`, or nil when unset or empty (GitHub sets it empty for fork and Dependabot PRs).
    /// Every test that calls serpapi.com skips without it.
    var apiKey: String!

    override func setUp() {
        super.setUp()
        let key = ProcessInfo.processInfo.environment["SERPAPI_API_KEY"]?.trimmingCharacters(in: .whitespacesAndNewlines)
        apiKey = (key?.isEmpty ?? true) ? nil : key
    }
    
    func testInitialization() {
        let params = [
            "api_key": "test_key",
            "engine": "google",
            "timeout": "30",
            "persistent": "false"
        ]
        let client = SerpApiClient(params: params)
        
        XCTAssertEqual(client.apiKey, "test_key")
        XCTAssertEqual(client.engine, "google")
        XCTAssertEqual(client.timeout, 30.0)
        XCTAssertEqual(client.persistent, false)
        // the library identifies itself with the User-Agent header, not a source param
        XCTAssertNil(client.params["source"])
    }

    func testDefaultParams() {
        let client = SerpApiClient()
        XCTAssertEqual(client.timeout, 120.0)
        XCTAssertEqual(client.persistent, true)
        XCTAssertTrue(client.params.isEmpty, "Unexpected default params: \(client.params)")
    }

    func testUserAgent() {
        let userAgent = SerpApi.userAgent
        XCTAssertTrue(userAgent.hasPrefix("serpapi-swift/\(SerpApi.version) swift/"), userAgent)
        let pattern = #"^serpapi-swift/\d+\.\d+\.\d+ swift/\d+\.\d+ \([A-Za-z]+; [a-z0-9_]+\)$"#
        XCTAssertNotNil(userAgent.range(of: pattern, options: .regularExpression), userAgent)
        XCTAssertFalse(userAgent.contains("unknown"), userAgent)
        #if os(macOS) && arch(arm64)
        XCTAssertTrue(userAgent.hasSuffix(" (macOS; arm64)"), userAgent)
        #endif
        #if compiler(>=6.5)
        XCTFail("Add a compiler rung to SerpApi.swiftVersion, which reports \(SerpApi.swiftVersion)")
        #endif
    }

    func testClientParamsDoNotIncludeClientSideOptions() {
        let client = SerpApiClient(params: [
            "api_key": "test_key",
            "engine": "google",
            "timeout": "30",
            "persistent": "false"
        ])

        XCTAssertNil(client.params["timeout"])
        XCTAssertNil(client.params["persistent"])
        XCTAssertEqual(client.params["api_key"], "test_key")
        XCTAssertEqual(client.params["engine"], "google")
    }

    func testRedactedURLStringMasksApiKey() throws {
        let url = try XCTUnwrap(URL(string: "https://serpapi.com/search?q=coffee&api_key=secret123&engine=google"))
        let redacted = SerpApiClient.redactedURLString(url)

        XCTAssertFalse(redacted.contains("secret123"))
        XCTAssertTrue(redacted.contains("api_key=REDACTED"))
        XCTAssertTrue(redacted.contains("q=coffee"))
    }
    
    // MARK: - Integration Tests
    
    func testSearch() async throws {
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")
        
        let client = SerpApiClient(params: ["api_key": apiKey, "engine": "google"])
        let results = try await client.search(params: ["q": "Coffee", "location": "Austin, TX"])
        
        XCTAssertNotNil(results["search_metadata"])
        XCTAssertNotNil(results["organic_results"])
        
        if let organic = results["organic_results"] as? [[String: Any]] {
            XCTAssertGreaterThan(organic.count, 0)
        }
    }
    
    func testHtmlSearch() async throws {
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")
        
        let client = SerpApiClient(params: ["api_key": apiKey, "engine": "google"])
        let html = try await client.html(params: ["q": "coffee"])

        // a JSON body would also pass a length check, so assert actual HTML content
        XCTAssertTrue(html.contains("<html"), "Expected HTML document")
        XCTAssertTrue(html.contains("</html>"), "Expected HTML document")
        XCTAssertTrue(html.contains("coffee"), "Expected query in HTML")
    }

    func testMarkdownSearch() async throws {
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")

        let client = SerpApiClient(params: ["api_key": apiKey, "engine": "google"])
        let md = try await client.markdown(params: ["q": "coffee"])

        // the Markdown output starts with a YAML frontmatter
        XCTAssertTrue(md.hasPrefix("---\n"), "Expected Markdown frontmatter")
        XCTAssertTrue(md.contains("search_metadata:"), "Expected search_metadata in frontmatter")
        XCTAssertTrue(md.contains("status: Success"))
        XCTAssertTrue(md.contains("q: coffee"))
    }

    func testSearchForcesJsonOutput() async throws {
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")

        // a default `output` must not leak into search(), which always asks for JSON
        let client = SerpApiClient(params: ["api_key": apiKey, "engine": "google", "output": "html"])
        let results = try await client.search(params: ["q": "coffee"])

        XCTAssertNotNil(results["search_metadata"])
        XCTAssertEqual(client.params["output"], "html")
    }

    func testLocation() async throws {
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")
        
        let client = SerpApiClient(params: ["api_key": apiKey])
        let locations = try await client.location(params: ["q": "Austin", "limit": "3"])
        
        XCTAssertGreaterThan(locations.count, 0)
        // Verify we found Austin, TX but don't hardcode ID which might change
        let austin = locations.first(where: { ($0["name"] as? String)?.contains("Austin") ?? false })
        XCTAssertNotNil(austin, "Should find Austin in locations")
    }
    
    func testAccount() async throws {
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")
        
        let client = SerpApiClient(params: ["api_key": apiKey])
        let account = try await client.account()
        
        XCTAssertNotNil(account["account_email"])
        XCTAssertNotNil(account["api_key"])
    }
    
    func testSearchArchive() async throws {
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")

        let client = SerpApiClient(params: ["api_key": apiKey])
        let searchID = try await ArchiveSearch.shared.id(apiKey: apiKey)
        let archive = try await client.searchArchive(searchID: searchID)

        guard let archiveDict = archive as? [String: Any] else {
            XCTFail("Archive result is not a dictionary")
            return
        }

        XCTAssertEqual((archiveDict["search_metadata"] as? [String: Any])?["id"] as? String, searchID)
    }

    func testSearchArchiveMd() async throws {
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")

        let client = SerpApiClient(params: ["api_key": apiKey])
        let searchID = try await ArchiveSearch.shared.id(apiKey: apiKey)

        // search in archive as Markdown
        guard let md = try await client.searchArchive(searchID: searchID, format: "md") as? String else {
            XCTFail("Archive result is not a string")
            return
        }
        XCTAssertTrue(md.hasPrefix("---\n"), "Expected Markdown frontmatter")
        XCTAssertTrue(md.contains("search_metadata:"), "Expected search_metadata in frontmatter")
        XCTAssertTrue(md.contains(searchID))
    }

    func testSearchArchiveIgnoresDefaultOutput() async throws {
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")

        // SerpApi honors `output` over the path extension, so a default `output` must not leak
        let client = SerpApiClient(params: ["api_key": apiKey, "output": "md"])
        let searchID = try await ArchiveSearch.shared.id(apiKey: apiKey)

        let archive = try await client.searchArchive(searchID: searchID, format: "html")
        let html = try XCTUnwrap(archive as? String)
        XCTAssertTrue(html.contains("</html>"), "Expected HTML, got: \(html.prefix(80))")
        XCTAssertFalse(html.hasPrefix("---\n"), "Expected HTML, not Markdown")
    }

    func testSearchArchiveEscapesID() async throws {
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")

        let client = SerpApiClient(params: ["api_key": apiKey])
        // an unescaped "../account" would resolve to the Account API
        do {
            _ = try await client.searchArchive(searchID: "../account")
            XCTFail("Should not resolve outside /searches")
        } catch SerpApiError.requestFailed(let msg) {
            XCTAssertTrue(msg.contains("404"), "Unexpected error message: \(msg)")
            XCTAssertTrue(msg.contains("/searches/..%2Faccount.json"), "Unexpected error message: \(msg)")
        }
        // an unescaped "?" would turn the rest of the id into query params
        do {
            _ = try await client.searchArchive(searchID: "abc?x=1", format: "md")
            XCTFail("Should not find a search")
        } catch SerpApiError.requestFailed(let msg) {
            XCTAssertTrue(msg.contains("Search not found"), "Unexpected error message: \(msg)")
            XCTAssertTrue(msg.contains("/searches/abc%3Fx%3D1.md"), "Unexpected error message: \(msg)")
        }
    }

    func testInvalidKey() async throws {
        // networked: offline equivalents live in RequestTests
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")
        let client = SerpApiClient(params: ["api_key": "invalid_key", "engine": "google"])
        
        do {
            _ = try await client.search(params: ["q": "Coffee"])
            XCTFail("Should fail with invalid key")
        } catch let error as SerpApiError {
            // Expected error
             switch error {
             case .requestFailed(let msg):
                 XCTAssertTrue(msg.contains("Invalid API key") || msg.contains("401"), "Unexpected error message: \(msg)")
             default:
                 XCTFail("Unexpected error type: \(error)")
             }
        } catch {
             XCTFail("Unexpected error type: \(error)")
        }
    }

    func testErrorDescriptions() {
        let errors: [SerpApiError] = [
            .invalidParams("param error"),
            .requestFailed("request failed"),
            .jsonParseError("parse error"),
            .invalidDecoder("decoder error"),
            .htmlParseError("text error")
        ]
        
        for error in errors {
            XCTAssertFalse(error.localizedDescription.isEmpty)
        }
        // shared by HTML and Markdown, so the text must not name a format
        XCTAssertEqual(SerpApiError.htmlParseError("bad bytes").errorDescription, "Response decode error: bad bytes")
    }
    
    func testClientDescription() {
        // Test with long key
        let longKeyClient = SerpApiClient(params: ["api_key": "1234567890", "engine": "google"])
        let desc1 = String(describing: longKeyClient)
        XCTAssertTrue(desc1.contains("1234****7890"))
        XCTAssertTrue(desc1.contains("google"))
        
        // Test with short key
        let shortKeyClient = SerpApiClient(params: ["api_key": "123", "engine": "google"])
        let desc2 = String(describing: shortKeyClient)
        XCTAssertTrue(desc2.contains("****"))
        
        // Test with no key
        let noKeyClient = SerpApiClient(params: ["engine": "google"])
        let desc3 = String(describing: noKeyClient)
        XCTAssertTrue(desc3.contains("nil"))
    }
    
    func testInvalidArchiveFormat() async {
        let client = SerpApiClient()
        do {
            _ = try await client.searchArchive(searchID: "123", format: "xml")
            XCTFail("Should fail with invalid format")
        } catch let error as SerpApiError {
            switch error {
            case .invalidDecoder(let msg):
                XCTAssertEqual(msg, "format must be json, html or md")
            default:
                XCTFail("Unexpected error type: \(error)")
            }
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }
    
    func testHtmlError() async throws {
        // networked: offline equivalents live in RequestTests
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")
        // Trigger an error in HTML mode (e.g. 401 with invalid key)
        let client = SerpApiClient(params: ["api_key": "invalid_key", "engine": "google"])
        do {
            _ = try await client.html(params: ["q": "Coffee"])
            XCTFail("Should fail with invalid key")
        } catch let error as SerpApiError {
            switch error {
            case .requestFailed(let msg):
                XCTAssertTrue(msg.contains("401"), "Should be a request failure with 401: \(msg)")
                XCTAssertTrue(msg.contains("Invalid API key"), "Should surface the SerpApi error: \(msg)")
                XCTAssertFalse(msg.contains("invalid_key"), "Should redact the API key: \(msg)")
            default:
                XCTFail("Unexpected error type: \(error)")
            }
        } catch {
             XCTFail("Unexpected error type: \(error)")
        }
    }

    func testMarkdownError() async throws {
        // networked: offline equivalents live in RequestTests
        try XCTSkipIf(apiKey == nil, "SERPAPI_API_KEY not set")
        // Trigger an error in Markdown mode (e.g. 401 with invalid key)
        let client = SerpApiClient(params: ["api_key": "invalid_key", "engine": "google"])
        do {
            _ = try await client.markdown(params: ["q": "Coffee"])
            XCTFail("Should fail with invalid key")
        } catch let error as SerpApiError {
            switch error {
            case .requestFailed(let msg):
                XCTAssertTrue(msg.contains("401"), "Should be a request failure with 401: \(msg)")
                XCTAssertTrue(msg.contains("Invalid API key"), "Should surface the SerpApi error: \(msg)")
                XCTAssertFalse(msg.contains("invalid_key"), "Should redact the API key: \(msg)")
            default:
                XCTFail("Unexpected error type: \(error)")
            }
        } catch {
             XCTFail("Unexpected error type: \(error)")
        }
    }

    func testSessionCleanup() {
        // Test that close() properly invalidates the session
        let client = SerpApiClient(params: ["api_key": "test_key"])
        // Call close to invalidate the session
        client.close()
        // If this doesn't crash, the invalidation worked
        // Note: deinit will also call invalidateAndCancel() automatically
    }

    func testMultipleClientsCleanup() {
        // Create and deallocate multiple clients to ensure cleanup doesn't leak resources
        for _ in 0..<10 {
            let client = SerpApiClient(params: ["api_key": "test_key"])
            // Explicit cleanup
            client.close()
        }
        // No crashes or resource exhaustion should occur
    }

    func testDeinitCleanup() {
        // Test that deinit automatically cleans up the session
        var client: SerpApiClient? = SerpApiClient(params: ["api_key": "test_key", "persistent": "true"])
        XCTAssertNotNil(client)
        // When client goes out of scope and is deallocated, deinit will call invalidateAndCancel()
        client = nil
        // No crashes should occur during deallocation
    }

    func testCancellationErrorCase() {
        let error = SerpApiError.cancellationError
        XCTAssertEqual(error.errorDescription, "Request was cancelled")
    }

    func testCancellationErrorDescription() {
        let error = SerpApiError.cancellationError
        XCTAssertEqual(error.errorDescription, "Request was cancelled")
    }

}

/// One live search shared by the archive tests, so they spend one search credit instead of three.
///
/// Each archive test fetches a different format (json, md, html), so each one covers its own request.
/// A failed search is kept, so one network error fails all three archive tests.
private actor ArchiveSearch {
    static let shared = ArchiveSearch()
    private var search: Task<String, Error>?

    /// `search_metadata.id` of a Google search for "coffee", made on the first call.
    func id(apiKey: String) async throws -> String {
        if let search {
            return try await search.value
        }
        let search = Task {
            let client = SerpApiClient(params: ["api_key": apiKey, "engine": "google"])
            let results = try await client.search(params: ["q": "coffee"])
            let metadata = try XCTUnwrap(results["search_metadata"] as? [String: Any], "Could not get search metadata")
            return try XCTUnwrap(metadata["id"] as? String, "Could not get search ID")
        }
        self.search = search
        return try await search.value
    }
}

// MARK: - Retry / Backoff

extension SerpApiTests {

    func testRetryConfigDefaults() {
        let client = SerpApiClient()
        XCTAssertEqual(client.maxRetries, 3)
        XCTAssertEqual(client.retryBaseDelay, 0.5)
        XCTAssertEqual(client.retryMaxDelay, 8.0)
    }

    func testRetryConfigCustom() {
        let client = SerpApiClient(params: [
            "max_retries": "5",
            "retry_base_delay": "1.5",
            "retry_max_delay": "30"
        ])
        XCTAssertEqual(client.maxRetries, 5)
        XCTAssertEqual(client.retryBaseDelay, 1.5)
        XCTAssertEqual(client.retryMaxDelay, 30)

        // Retry config is client-side only and must not leak into outgoing query params
        XCTAssertNil(client.params["max_retries"])
        XCTAssertNil(client.params["retry_base_delay"])
        XCTAssertNil(client.params["retry_max_delay"])
    }

    func testRetryConfigDisabledAndNegativeClamped() {
        XCTAssertEqual(SerpApiClient(params: ["max_retries": "0"]).maxRetries, 0)
        // Negative values are clamped to zero
        XCTAssertEqual(SerpApiClient(params: ["max_retries": "-5"]).maxRetries, 0)
    }

    func testIsRetryableStatus() {
        for code in [429, 500, 502, 503, 504] {
            XCTAssertTrue(SerpApiClient.isRetryable(status: code), "\(code) should be retryable")
        }
        for code in [200, 400, 401, 403, 404] {
            XCTAssertFalse(SerpApiClient.isRetryable(status: code), "\(code) should not be retryable")
        }
    }

    func testIsRetryableURLError() {
        for code: URLError.Code in [.timedOut, .networkConnectionLost, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed] {
            XCTAssertTrue(SerpApiClient.isRetryable(urlError: URLError(code)))
        }
        // Cancellation must never be retried
        XCTAssertFalse(SerpApiClient.isRetryable(urlError: URLError(.cancelled)))
        XCTAssertFalse(SerpApiClient.isRetryable(urlError: URLError(.badURL)))
    }

    func testBackoffDelayWithinBounds() {
        let base = 0.5
        let maxDelay = 8.0
        for attempt in 0..<6 {
            let delay = SerpApiClient.backoffDelay(attempt: attempt, base: base, max: maxDelay)
            let expectedCap = Swift.min(maxDelay, base * pow(2.0, Double(attempt)))
            XCTAssertGreaterThanOrEqual(delay, 0)
            XCTAssertLessThanOrEqual(delay, expectedCap)
        }
    }

    func testBackoffDelayCappedAtMax() {
        // A large attempt index must never exceed the configured ceiling
        for _ in 0..<50 {
            let delay = SerpApiClient.backoffDelay(attempt: 20, base: 0.5, max: 8.0)
            XCTAssertLessThanOrEqual(delay, 8.0)
        }
    }

    func testBackoffDelayZeroBaseIsZero() {
        XCTAssertEqual(SerpApiClient.backoffDelay(attempt: 3, base: 0, max: 8.0), 0)
    }

    func testParseRetryAfterSeconds() {
        XCTAssertEqual(SerpApiClient.parseRetryAfter("5"), 5)
        XCTAssertEqual(SerpApiClient.parseRetryAfter("  10  "), 10)
        XCTAssertEqual(SerpApiClient.parseRetryAfter("0"), 0)
        // Negative delta clamps to zero
        XCTAssertEqual(SerpApiClient.parseRetryAfter("-5"), 0)
    }

    func testParseRetryAfterHTTPDate() {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        let header = formatter.string(from: Date().addingTimeInterval(120))
        let parsed = SerpApiClient.parseRetryAfter(header)
        XCTAssertNotNil(parsed)
        // ~120s minus a tiny elapsed amount
        XCTAssertGreaterThan(parsed ?? 0, 100)
        XCTAssertLessThanOrEqual(parsed ?? 0, 120)
    }

    func testParseRetryAfterInvalid() {
        XCTAssertNil(SerpApiClient.parseRetryAfter("not-a-date"))
        XCTAssertNil(SerpApiClient.parseRetryAfter(""))
    }
}
