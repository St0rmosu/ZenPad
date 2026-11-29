import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@MainActor
public final class ZenFaviconCache: ObservableObject {
    public static let shared = ZenFaviconCache()
    
    @Published public private(set) var images: [String: UIImage] = [:]
    @Published public private(set) var dominantColors: [String: Color] = [:]
    @Published public private(set) var darkIcons: Set<String> = []
    private var inFlight: Set<String> = []
    
    private init() {}
    
    public func cacheKey(for url: URL) -> String {
        guard let host = url.host?.lowercased(), !host.isEmpty else { return url.absoluteString }
        return host
    }
    
    public func faviconURL(for url: URL) -> URL? {
        guard let host = url.host, !host.isEmpty else { return nil }
        if host.contains("mail.google.com") {
            return URL(string: "https://ssl.gstatic.com/ui/v1/icons/mail/rfr/gmail.ico")
        }
        if host.contains("drive.google.com") {
            return URL(string: "https://ssl.gstatic.com/images/branding/product/1x/drive_2020q4_48dp.png")
        }
        return URL(string: "https://www.google.com/s2/favicons?domain=\(host)&sz=256")
    }
    
    public func image(for url: URL) -> UIImage? {
        let key = cacheKey(for: url)
        if let img = images[key] { return img }
        loadIfNeeded(for: url, key: key)
        return nil
    }
    
    public func color(for url: URL) -> Color? {
        let key = cacheKey(for: url)
        if let c = dominantColors[key] { return c }
        loadIfNeeded(for: url, key: key)
        return nil
    }
    
    private func loadIfNeeded(for url: URL, key: String) {
        guard !inFlight.contains(key), let favURL = faviconURL(for: url) else { return }
        inFlight.insert(key)
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: favURL)
                if let uiImage = UIImage(data: data) {
                    let (extracted, isDarkIcon) = Self.analyzeIcon(uiImage)
                    self.images[key] = uiImage
                    if let extracted {
                        self.dominantColors[key] = extracted
                    }
                    if isDarkIcon {
                        self.darkIcons.insert(key)
                    }
                }
            } catch {
                // Ignore network failure and keep fallback icon
            }
            self.inFlight.remove(key)
        }
    }
    
    private static func analyzeIcon(_ image: UIImage) -> (Color?, Bool) {
        guard let cgImage = image.cgImage else { return (nil, false) }
        let width = 16
        let height = 16
        var rawData = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &rawData,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return (nil, false) }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        
        var bestR: CGFloat = 0, bestG: CGFloat = 0, bestB: CGFloat = 0
        var totalWeight: CGFloat = 0
        var lumSum: CGFloat = 0
        var visiblePixels: CGFloat = 0
        
        for i in stride(from: 0, to: rawData.count, by: 4) {
            let a = CGFloat(rawData[i + 3]) / 255.0
            if a < 0.25 { continue }
            let r = CGFloat(rawData[i]) / 255.0
            let g = CGFloat(rawData[i + 1]) / 255.0
            let b = CGFloat(rawData[i + 2]) / 255.0
            
            lumSum += (0.299 * r + 0.587 * g + 0.114 * b) * a
            visiblePixels += a
            
            let maxC = max(r, g, b)
            let minC = min(r, g, b)
            let saturation = maxC > 0 ? (maxC - minC) / maxC : 0
            let brightness = maxC
            if saturation < 0.15 && (brightness > 0.88 || brightness < 0.15) { continue }
            let weight = (0.3 + saturation * 2.5) * a
            bestR += r * weight
            bestG += g * weight
            bestB += b * weight
            totalWeight += weight
        }
        
        let avgLum = visiblePixels > 0 ? lumSum / visiblePixels : 0.5
        let isDarkIcon = avgLum < 0.28
        
        guard totalWeight > 0 else { return (nil, isDarkIcon) }
        let uiCol = UIColor(
            red: min(1.0, bestR / totalWeight),
            green: min(1.0, bestG / totalWeight),
            blue: min(1.0, bestB / totalWeight),
            alpha: 1.0
        )
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiCol.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        // Boost brightness & saturation like Zen's color-mix so dark brand icons stay vivid on dark tiles
        let vivid = Color(hue: Double(h), saturation: Double(max(s, 0.52)), brightness: Double(max(b, 0.72)))
        return (vivid, isDarkIcon)
    }
}

public struct ZenFaviconView: View {
    public let url: URL
    public let size: CGFloat
    @ObservedObject private var cache = ZenFaviconCache.shared
    
    public init(url: URL, size: CGFloat = 18) {
        self.url = url
        self.size = size
    }
    
    public var body: some View {
        Group {
            if let uiImage = cache.image(for: url) {
                Image(uiImage: uiImage)
                    .resizable()
                    .interpolation(.high)
                    .antialiased(true)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            } else {
                fallbackIcon
            }
        }
        .frame(width: size, height: size)
    }
    
    private var fallbackIcon: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Color.white.opacity(0.12))
            
            if let host = url.host, let firstChar = host.first {
                Text(String(firstChar).uppercased())
                    .font(.system(size: size * 0.6, weight: .bold))
                    .foregroundColor(.white)
            } else {
                Image(systemName: "globe")
                    .font(.system(size: size * 0.6))
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: size, height: size)
    }
}
