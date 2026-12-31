# Changelog

All notable changes to this project are documented in this file.

## [1.1.0] - 2026-12-09

### Added

- `markdown(params:)` returns the search results as Markdown (`output=md`), for LLM / RAG pipelines.
  Like `html()`, it returns any HTTP 200 response as is, so a search with no results returns
  SerpApi's JSON `error` body as text. Only non-2xx responses raise.
- `searchArchive(searchID:format:)` accepts `format: "md"` (`/searches/{id}.md`).
- Every request sends a `User-Agent` header naming the library, Swift and platform,
  e.g. `serpapi-swift/1.1.0 swift/6.3 (macOS; arm64)`, so SerpApi can report usage by library version.
  The value is public as `SerpApi.userAgent`.
- HTML and Markdown errors now include the SerpApi `error` message from the JSON error body,
  e.g. `Invalid API key`, or a truncated preview of a non-JSON body.
  Previously `html()` and archive HTML only reported the status code.

### Behavior changes

- The library no longer adds `source=serpapi-swift:<version>` to every request; the `User-Agent` header replaces it.
  A `source` passed to the constructor or to a call is still sent as given, and `client.params` no longer contains one.
- Responses are no longer cached by URLSession. SerpApi marks results `Cache-Control: public`, so the default
  `URLCache.shared` stored them on disk, keyed by the request URL including the API key, and could answer a
  repeated call locally. Every call now reaches SerpApi, which still caches identical searches for an hour.
- `html(params:)` now really sends `output=html` and returns the engine's HTML.
  It previously sent no `output` param and returned the JSON response as text.
- `search(params:)` always sends `output=json`, even when `output` is set in the constructor or per call.
  The constructor params are not mutated.
- `searchArchive(searchID:format:)` percent-encodes the search id as a single path segment,
  so characters such as `/`, `?` and `#` can no longer change the request path or query.
- `searchArchive(searchID:format:)` sends `output=<format>`, so an `output` set in the constructor
  no longer overrides the requested format (SerpApi honors `output` over the path extension).
- Errors for non-2xx JSON responses without an `error` field show a truncated preview of the raw body.
- `SerpApiError.htmlParseError` describes itself as `Response decode error: ...`, since it also covers Markdown.

### Internal

- Tests, demos and the Rakefile read the API key from `SERPAPI_API_KEY` (was `SERPAPI_KEY`).
- SwiftLint 0.65.1 runs in strict mode in a separate CI job and in the default `rake` pipeline.
  The CI download is checksum-verified.
- CI test failures are no longer ignored, and the coverage report reads the right test binary.
- The live test suite runs once per CI run, in the required `Test` job, which also measures coverage.
  The three archive tests share one search, so a CI run spends at most 5 search credits instead of 14.

## [1.0.0] - 2026-06-08

- Initial release: `search`, `html`, `location`, `account` and `searchArchive` with Swift async/await,
  persistent `URLSession` connections, configurable timeout, automatic retries with exponential backoff,
  and API key redaction in error messages.
