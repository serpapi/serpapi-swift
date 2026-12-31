# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
# Build the library
swift build

# Run tests (requires SERPAPI_API_KEY for integration tests)
# Note: must set DEVELOPER_DIR or XCTest won't be found
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test

# Run tests for example apps
swift test --package-path Examples/Demo
swift test --package-path Examples/EventsDemo

# Run the CLI demo
swift run --package-path Examples/Demo

# Run the EventsDemo GUI (macOS)
swift run --package-path Examples/EventsDemo

# Lint
swiftlint

# Generate DocC documentation
swift package generate-documentation
```

Using Rake:
```bash
rake            # full pipeline: check, dependency, version, lint, build, test, oobt
rake build      # build library only
rake test       # run tests
rake lint       # swiftlint --strict (CI pins SwiftLint 0.65.1)
rake format     # swiftformat
rake demo       # run CLI demo
rake events     # run EventsDemo GUI
rake coverage   # test with coverage report (offline: env -u SERPAPI_API_KEY rake coverage)
rake tag        # create git tag from version in Version.swift
```

Integration tests require `SERPAPI_API_KEY` env var; they are skipped automatically when it is absent or empty
(GitHub sets it empty for fork and Dependabot PRs). Every test that calls serpapi.com is gated this way,
including the invalid-key error tests, so `env -u SERPAPI_API_KEY rake test` runs fully offline.
The env var is `SERPAPI_API_KEY`, a deliberate departure from the SDK spec's `SERPAPI_KEY` (F9); CI reads it from the `SERPAPI_API_KEY` org secret.
Offline tests in `Tests/SerpApiTests/RequestTests.swift` stub the network with `StubURLProtocol`, passed through the internal `init(params:protocolClasses:)`.

## Architecture

### Library (`Sources/SerpApi/`)

A small public API surface:

- **`SerpApiClient`** — the main class. Initialized with a `[String: String]` params dict. Client-side params (`timeout`, `persistent`, `max_retries`, `retry_base_delay`, `retry_max_delay`) are consumed by the constructor and stripped before being sent to the API. All requests go through the private `get(endpoint:decoder:params:)` method which merges constructor params with per-call overrides.
- **`SerpApiError`** — a `LocalizedError` enum with cases: `invalidParams`, `requestFailed`, `jsonParseError`, `invalidDecoder`, `htmlParseError`, `cancellationError`. Non-2xx responses raise `requestFailed` with the status, the redacted URL and SerpApi's JSON `error` message (or a truncated body preview). Only the status decides: a 200 is returned as is, even a JSON `error` body (SerpApi's answer to a search with no results), as in serpapi-ruby.
- **`Version`** — a single `static let version` string, used in the User-Agent.
- **`UserAgent`** — `SerpApi.userAgent` (`serpapi-swift/<version> swift/<compiler> (<os>; <arch>)`), set once in the session's `httpAdditionalHeaders`. The library adds no `source` param; a caller's `source` is sent as given. The Swift version comes from a `#if compiler(>=…)` ladder: add a rung when a new Swift minor ships.

Public API methods:
| Method | Endpoint | Returns |
|--------|----------|---------|
| `search(params:)` | `/search?output=json` | `[String: Any]` |
| `html(params:)` | `/search?output=html` | `String` |
| `markdown(params:)` | `/search?output=md` | `String` |
| `location(params:)` | `/locations.json` | `[[String: Any]]` |
| `account(apiKey:)` | `/account` | `[String: Any]` |
| `searchArchive(searchID:format:)` | `/searches/{id}.json\|html\|md?output=<format>` (id path-escaped) | `Any` |

`markdown(params:)` deliberately departs from the SDK spec's `md` name (F3): Swift's API Design Guidelines avoid abbreviations. Don't rename it back.

### Examples (`Examples/`)

Each example is a standalone Swift package that depends on the local library via `path: "../../"`.

- **`Examples/Demo`** — CLI executable that exercises all six public API methods sequentially.
- **`Examples/EventsDemo`** — macOS/iOS SwiftUI app. Uses MVVM: `EventsViewModel` fetches Google Events results from SerpApi and exposes them to `ContentView`, `EventsListView`, `FiltersView`, and `ProfileView`. Theme constants live in `SerpApiTheme.swift`.

### Concurrency and networking

`SerpApiClient` uses `async/await` throughout. Session mode is controlled by the `persistent` param: `"true"` (default) uses `URLSessionConfiguration.default` for connection pooling; `"false"` uses `.ephemeral`. Both set `urlCache = nil`: SerpApi responses are `Cache-Control: public` and would otherwise be cached on disk with the API key in the URL. The `api_key` param is redacted from URLs in error messages via `redactedURLString(_:)`.
