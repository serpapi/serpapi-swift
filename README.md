# SerpApi Swift Library

[![CI](https://img.shields.io/github/actions/workflow/status/serpapi/serpapi-swift/ci.yml?branch=main&label=CI)](https://github.com/serpapi/serpapi-swift/actions/workflows/ci.yml)
[![SerpApi](https://img.shields.io/badge/SerpApi-Swift-blue)](https://serpapi.com)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange)](https://swift.org)

Integrate search data into your AI workflow, RAG / fine-tuning, or iOS/macOS application using this official wrapper for [SerpApi](https://serpapi.com).

SerpApi supports Google, Google Maps, Google Shopping, Baidu, Yandex, Yahoo, eBay, App Stores, and [more](https://serpapi.com).

Query a vast range of data at scale, including web search results, flight schedules, stock market data, news headlines, and [more](https://serpapi.com).

## Features

* **Configurable Session Mode**: Uses persistent `URLSession` pooling by default, with optional ephemeral mode via `"persistent": "false"`.
* **Async/Await**: Native Swift concurrency support for non-blocking operations.
* **HTML and Markdown Output**: Raw search engine HTML via `html()`, and Markdown for LLM / RAG pipelines via `markdown()`.
* **Type-Safe**: Clean API design with error handling.
* **Extensive Documentation**: Easy to follow with real-world examples.

## Installation

### Swift Package Manager

Add the following to your `Package.swift` dependencies:

```swift
dependencies: [
    .package(url: "https://github.com/serpapi/serpapi-swift", from: "1.1.0")
]
```

Or add it via Xcode: `File > Add Packages...` and search for `https://github.com/serpapi/serpapi-swift`.

## Quick start

```swift
import SerpApi

// Initialize the client
let client = SerpApiClient(params: ["engine": "google", "api_key": "YOUR_API_KEY"])

// Perform a search
do {
    let results = try await client.search(params: ["q": "coffee"])
    print(results)
} catch {
    print(error)
}
```

The SerpApi key can be obtained from [serpapi.com/signup](https://serpapi.com/users/sign_up?plan=free).

Demo of the Events example app (macOS GUI):

<video src="media/serpapi_swift_event.mp4" controls playsinline width="100%"></video>

## Advanced usage

### Configuration

You can configure the client with default parameters that will be applied to every request.

```swift
let client = SerpApiClient(params: [
    "engine": "google",
    "api_key": ProcessInfo.processInfo.environment["SERPAPI_API_KEY"] ?? "",
    "timeout": "30",   // HTTP timeout in seconds (default: 120)
    "persistent": "true" // Use persistent session; set "false" for ephemeral mode
])

// Override specific parameters per request
let results = try await client.search(params: [
    "q": "Coffee",
    "location": "Austin, TX"
])
```

Every request sends a `User-Agent` header such as `serpapi-swift/1.1.0 swift/6.3 (macOS; arm64)`,
available as `SerpApi.userAgent`. Responses are not cached on the client: SerpApi caches identical searches
for one hour on its side (pass `"no_cache": "true"` to force a fresh search).

### Retries & exponential backoff

Transient failures (HTTP `429`/`5xx` and brief network errors) are retried automatically using full-jitter exponential backoff. The server's `Retry-After` header is honored when present. Retry behavior is **optional and fully configurable** — it defaults to `max_retries = 3` and can be disabled by setting `max_retries` to `"0"`.

```swift
let client = SerpApiClient(params: [
    "engine": "google",
    "api_key": "YOUR_API_KEY",
    "max_retries": "3",        // retry attempts for transient failures (default: 3, set "0" to disable)
    "retry_base_delay": "0.5", // base delay in seconds for backoff (default: 0.5)
    "retry_max_delay": "8.0"   // cap for any single backoff wait, also caps Retry-After (default: 8.0)
])
```

Only transient failures are retried — client errors such as `401` (invalid key) fail immediately, and cancellation always propagates without being retried.

### Asynchronous searches

SerpApi supports non-blocking search submission via `async=true`. This allows you to submit a batch of searches and retrieve them later.

```swift
// Submit search with async=true
let response = try await client.search(params: ["q": "Tesla", "async": "true"])

if let searchMetadata = response["search_metadata"] as? [String: Any],
   let searchID = searchMetadata["id"] as? String {
    
    // Retrieve results later using the Search Archive API
    let archived = try await client.searchArchive(searchID: searchID)
    print(archived)
}
```

### HTML output

Get the raw HTML from the search engine.

```swift
let html = try await client.html(params: ["q": "Coffee"])
print(html) // "<!doctype html>..."
```

### Markdown Output

Get the search results converted to Markdown — handy for feeding results directly into LLMs / RAG pipelines.

```swift
let md = try await client.markdown(params: ["q": "Coffee"])
print(md)
```

## APIs Supported

### Location API

```swift
let locations = try await client.location(params: ["q": "Austin", "limit": "3"])
for location in locations {
    print(location["name"] ?? "")
}
```

### Search Archive API

Retrieve past search results (free of charge).

```swift
let results = try await client.searchArchive(searchID: "SEARCH_ID")

// or as HTML / Markdown
let md = try await client.searchArchive(searchID: "SEARCH_ID", format: "md") as? String
```

### Account API

Get your account information and usage.

```swift
let account = try await client.account()
print(account)
```

## Developer guide

### Dependencies
Ruby and Rake must be installed to run the tests and demo, as well Swift via Xcode command line tools.

```bash
brew install ruby
```

### Tests

To run the tests, you need a SerpApi key set in your environment variables.

```bash
export SERPAPI_API_KEY="your_key"
rake test
```

To run tests with a coverage report:

```bash
export SERPAPI_API_KEY="your_key"
rake coverage
```

### Demo

Run the command-line demo application to see the library in action.

```bash
rake demo
```

### Examples

The repository includes standalone example packages in the `Examples` directory. Keeping examples in separate packages ensures the core library remains platform-agnostic and easy to integrate, while providing a "real-world" testing ground for the SDK.

*   **Demo**: A command-line tool showing basic search, HTML output, and API interactions.
*   **EventsDemo**: A full SwiftUI iOS / macOS application for searching local events with GPS support and date filtering.

To run the **EventsDemo**:
*   **Via CLI** (macOS Simulator):
    ```bash
    rake ios
    ```
    *(Requires full Xcode installation. The task will attempt to find/boot a simulator and launch the app.)*
*   **Via CLI** (macOS Desktop version):
    ```bash
    rake events
    ```
*   **Via Xcode** (Full iOS App):
    1. Open `Package.swift` in Xcode.
    2. Select the `EventsDemo` scheme.
    3. Select an iOS Simulator and press `Run`.

### Documentation

Generate documentation using:

```bash
rake doc
```

For the full list of targets, run:

```bash
rake -T
```

## License

[MIT License](LICENSE)
