import Foundation

/// Parsed 3D LUT ready for CoreImage `CIColorCubeWithColorSpace`
struct ParsedLUT {
    let dimension: Int
    let data: Data
}

/// High-speed `.cube` 3D LUT parser with in-memory caching for 60fps viewfinder switching.
final class CubeLUTParser {
    static let shared = CubeLUTParser()

    private var cache: [String: ParsedLUT] = [:]
    private let lock = NSLock()

    private init() {}

    func clearCache() {
        lock.lock()
        cache.removeAll()
        lock.unlock()
    }

    func loadLUT(from url: URL) -> ParsedLUT? {
        let key = url.path
        lock.lock()
        if let cached = cache[key] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            return nil
        }
        guard let parsed = parse(cubeText: content) else {
            return nil
        }

        lock.lock()
        cache[key] = parsed
        lock.unlock()
        return parsed
    }

    func parse(cubeText: String) -> ParsedLUT? {
        var size = 0
        var domainMin: (Float, Float, Float) = (0, 0, 0)
        var domainMax: (Float, Float, Float) = (1, 1, 1)
        var floats: [Float] = []

        let lines = cubeText.split(whereSeparator: \.isNewline)
        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                continue
            }

            if trimmed.hasPrefix("LUT_3D_SIZE") {
                let parts = trimmed.split(whereSeparator: \.isWhitespace)
                if parts.count >= 2, let parsedSize = Int(parts[1]), parsedSize >= 2, parsedSize <= 65 {
                    size = parsedSize
                    floats.reserveCapacity(size * size * size * 4)
                }
                continue
            }

            if trimmed.hasPrefix("DOMAIN_MIN") {
                let parts = trimmed.split(whereSeparator: \.isWhitespace)
                if parts.count >= 4,
                   let r = Float(parts[1]), let g = Float(parts[2]), let b = Float(parts[3]) {
                    domainMin = (r, g, b)
                }
                continue
            }

            if trimmed.hasPrefix("DOMAIN_MAX") {
                let parts = trimmed.split(whereSeparator: \.isWhitespace)
                if parts.count >= 4,
                   let r = Float(parts[1]), let g = Float(parts[2]), let b = Float(parts[3]) {
                    domainMax = (r, g, b)
                }
                continue
            }

            // Skip other metadata headers (TITLE, LUT_1D_SIZE, etc.)
            if let first = trimmed.first, !first.isNumber && first != "-" && first != "." {
                continue
            }

            let parts = trimmed.split(whereSeparator: \.isWhitespace)
            if parts.count >= 3,
               let r = Float(parts[0]),
               let g = Float(parts[1]),
               let b = Float(parts[2]) {
                let nr = normalize(r, minVal: domainMin.0, maxVal: domainMax.0)
                let ng = normalize(g, minVal: domainMin.1, maxVal: domainMax.1)
                let nb = normalize(b, minVal: domainMin.2, maxVal: domainMax.2)
                floats.append(nr)
                floats.append(ng)
                floats.append(nb)
                floats.append(1.0)
            }
        }

        guard size > 0 else { return nil }
        let expectedCount = size * size * size * 4
        guard floats.count == expectedCount else { return nil }

        let data = floats.withUnsafeBufferPointer { buffer in
            Data(buffer: buffer)
        }
        return ParsedLUT(dimension: size, data: data)
    }

    private func normalize(_ value: Float, minVal: Float, maxVal: Float) -> Float {
        let span = max(maxVal - minVal, 0.0001)
        return min(max((value - minVal) / span, 0.0), 1.0)
    }
}
