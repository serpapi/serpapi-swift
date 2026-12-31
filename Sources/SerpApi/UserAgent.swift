extension SerpApi {
    /// `User-Agent` header sent with every request, so SerpApi can report library usage
    /// by library version, Swift version and platform, e.g. `serpapi-swift/1.1.0 swift/6.3 (macOS; arm64)`.
    public static let userAgent = "serpapi-swift/\(version) swift/\(swiftVersion) (\(operatingSystem); \(architecture))"

    /// Version of the Swift compiler that built the library, to the minor version.
    ///
    /// Swift has no runtime API for it, so a compiler newer than the newest version listed reports that version.
    static var swiftVersion: String {
        #if compiler(>=6.4)
        return "6.4"
        #elseif compiler(>=6.3)
        return "6.3"
        #else
        // swift-tools-version 6.2 is the oldest compiler that can build the package
        return "6.2"
        #endif
    }

    /// Operating system, named as in Swift's `os()` build condition.
    static var operatingSystem: String {
        #if os(macOS)
        return "macOS"
        #elseif os(iOS)
        return "iOS"
        #elseif os(tvOS)
        return "tvOS"
        #elseif os(watchOS)
        return "watchOS"
        #elseif os(visionOS)
        return "visionOS"
        #elseif os(Android)
        return "Android"
        #elseif os(Linux)
        return "Linux"
        #elseif os(Windows)
        return "Windows"
        #elseif os(FreeBSD)
        return "FreeBSD"
        #elseif os(OpenBSD)
        return "OpenBSD"
        #elseif os(WASI)
        return "WASI"
        #else
        return "unknown"
        #endif
    }

    /// CPU architecture, named as in Swift's `arch()` build condition.
    static var architecture: String {
        #if arch(arm64)
        return "arm64"
        #elseif arch(x86_64)
        return "x86_64"
        #elseif arch(arm64_32)
        return "arm64_32"
        #elseif arch(arm)
        return "arm"
        #elseif arch(i386)
        return "i386"
        #elseif arch(wasm32)
        return "wasm32"
        #elseif arch(riscv64)
        return "riscv64"
        #elseif arch(powerpc64le)
        return "powerpc64le"
        #elseif arch(s390x)
        return "s390x"
        #else
        return "unknown"
        #endif
    }
}
