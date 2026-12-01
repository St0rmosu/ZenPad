import Foundation
import WebKit

public struct ZenUserscript: Identifiable, Hashable, Codable {
    public let id: UUID
    public var name: String
    public var matchPattern: String
    public var source: String
    public var isEnabled: Bool
    public var runAtStart: Bool
    public var iconURL: String?
    
    public init(
        id: UUID = UUID(),
        name: String,
        matchPattern: String = "*",
        source: String,
        isEnabled: Bool = true,
        runAtStart: Bool = false,
        iconURL: String? = nil
    ) {
        self.id = id
        self.name = name
        self.matchPattern = matchPattern
        self.source = source
        self.isEnabled = isEnabled
        self.runAtStart = runAtStart
        self.iconURL = iconURL
    }
    
    public func matches(url: URL) -> Bool {
        let pat = matchPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        if pat.isEmpty || pat == "*" || pat == "*://*/*" || pat == "<all_urls>" {
            return true
        }
        let host = url.host?.lowercased() ?? ""
        let abs = url.absoluteString.lowercased()
        let cleaned = pat
            .replacingOccurrences(of: "*://", with: "")
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
            .replacingOccurrences(of: "/*", with: "")
            .replacingOccurrences(of: "*.", with: "")
            .lowercased()
        return host.contains(cleaned) || abs.contains(cleaned)
    }
    
    /// Parses standard Tampermonkey/Violentmonkey `==UserScript==` headers from `.user.js` files
    public static func parseUserJS(source: String, fallbackName: String) -> ZenUserscript {
        var name = fallbackName
        var match = "*"
        var runAtStart = false
        var iconURL: String? = nil
        
        for line in source.components(separatedBy: .newlines).prefix(60) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.contains("==/UserScript==") { break }
            if let range = trimmed.range(of: "@name") {
                let val = trimmed[range.upperBound...].trimmingCharacters(in: .whitespaces)
                if !val.isEmpty { name = val }
            } else if let range = trimmed.range(of: "@match") ?? trimmed.range(of: "@include") {
                let val = trimmed[range.upperBound...].trimmingCharacters(in: .whitespaces)
                if !val.isEmpty { match = val }
            } else if let range = trimmed.range(of: "@icon") ?? trimmed.range(of: "@icon64") {
                let val = trimmed[range.upperBound...].trimmingCharacters(in: .whitespaces)
                if val.hasPrefix("http") { iconURL = val }
            } else if trimmed.contains("@run-at") && trimmed.contains("document-start") {
                runAtStart = true
            }
        }
        
        return ZenUserscript(name: name, matchPattern: match, source: source, isEnabled: true, runAtStart: runAtStart, iconURL: iconURL)
    }
}

@MainActor
public final class ZenAdBlockEngine: ObservableObject {
    public static let shared = ZenAdBlockEngine()
    
    private let defaults = UserDefaults.standard
    private let ruleListIdentifier = "com.lollo.ZenPad.uBlockRules.v1"
    
    @Published public var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: "zen.ublock.enabled") }
    }
    @Published public var youtubeAdSkipEnabled: Bool {
        didSet { defaults.set(youtubeAdSkipEnabled, forKey: "zen.ublock.ytSkip") }
    }
    @Published public var blockTrackersAndAnalytics: Bool {
        didSet { defaults.set(blockTrackersAndAnalytics, forKey: "zen.ublock.trackers") }
    }
    @Published public var disabledHosts: Set<String> {
        didSet { defaults.set(Array(disabledHosts), forKey: "zen.ublock.disabledHosts") }
    }
    @Published public var customBlockedDomains: [String] {
        didSet { defaults.set(customBlockedDomains, forKey: "zen.ublock.customDomains") }
    }
    @Published public var userscripts: [ZenUserscript] {
        didSet { saveUserscripts() }
    }
    @Published public private(set) var compiledRuleCount: Int = 0
    
    private var cachedRuleList: WKContentRuleList?
    
    private init() {
        let d = UserDefaults.standard
        self.isEnabled = d.object(forKey: "zen.ublock.enabled") as? Bool ?? true
        self.youtubeAdSkipEnabled = d.object(forKey: "zen.ublock.ytSkip") as? Bool ?? true
        self.blockTrackersAndAnalytics = d.object(forKey: "zen.ublock.trackers") as? Bool ?? true
        self.disabledHosts = Set(d.stringArray(forKey: "zen.ublock.disabledHosts") ?? [])
        self.customBlockedDomains = d.stringArray(forKey: "zen.ublock.customDomains") ?? []
        
        if let data = d.data(forKey: "zen.userscripts.v1"),
           let decoded = try? JSONDecoder().decode([ZenUserscript].self, from: data) {
            self.userscripts = decoded
        } else {
            self.userscripts = []
        }
        
        Task {
            await compileRules()
        }
    }
    
    public func isAdBlockActive(for host: String?) -> Bool {
        guard isEnabled else { return false }
        guard let host = host?.lowercased(), !host.isEmpty else { return true }
        return !disabledHosts.contains(host)
    }
    
    public func toggleHost(_ host: String) {
        let clean = host.lowercased()
        if disabledHosts.contains(clean) {
            disabledHosts.remove(clean)
        } else {
            disabledHosts.insert(clean)
        }
    }
    
    public func compileRules() async {
        guard isEnabled else {
            cachedRuleList = nil
            compiledRuleCount = 0
            return
        }
        
        let rules = buildContentBlockerRules()
        compiledRuleCount = rules.count
        guard let data = try? JSONSerialization.data(withJSONObject: rules),
              let jsonString = String(data: data, encoding: .utf8) else {
            return
        }
        
        do {
            let compiled = try await WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: ruleListIdentifier,
                encodedContentRuleList: jsonString
            )
            self.cachedRuleList = compiled
        } catch {
            // Keep previous compiled rules if compilation fails
        }
    }
    
    public func apply(to webView: WKWebView, pageURL: URL? = nil) {
        let ucc = webView.configuration.userContentController
        ucc.removeAllContentRuleLists()
        ucc.removeAllUserScripts()
        
        if let ruleList = cachedRuleList, isEnabled {
            ucc.add(ruleList)
        }
        
        // Always inject Zen Touch Long-Press Glance script (no iOS native link preview popup)
        let glanceTouchScript = WKUserScript(
            source: Self.zenTouchGlanceScript,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        ucc.addUserScript(glanceTouchScript)
        
        let host = (pageURL ?? webView.url)?.host
        if isAdBlockActive(for: host) && youtubeAdSkipEnabled {
            let ytScript = WKUserScript(
                source: Self.uBlockCosmeticAndYouTubeScript,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: false
            )
            ucc.addUserScript(ytScript)
        }
        
        let targetURL = pageURL ?? webView.url
        for script in userscripts where script.isEnabled {
            if let url = targetURL {
                guard script.matches(url: url) else { continue }
            }
            let wkScript = WKUserScript(
                source: script.source,
                injectionTime: script.runAtStart ? .atDocumentStart : .atDocumentEnd,
                forMainFrameOnly: true
            )
            ucc.addUserScript(wkScript)
        }
    }
    
    // MARK: - uBlock Origin / EasyList / EasyPrivacy Core Rule Generator
    private func buildContentBlockerRules() -> [[String: Any]] {
        var rules: [[String: Any]] = []
        let unlessTop = Array(disabledHosts)
        
        func addBlockRule(urlFilter: String, resourceTypes: [String]? = nil) {
            var trigger: [String: Any] = ["url-filter": urlFilter]
            if let resourceTypes {
                trigger["resource-type"] = resourceTypes
            }
            if !unlessTop.isEmpty {
                trigger["unless-top-url"] = unlessTop.map { ".*\\Q\($0)\\E.*" }
            }
            rules.append([
                "trigger": trigger,
                "action": ["type": "block"]
            ])
        }
        
        // 1. Core Ad Networks (uBlock Filters + EasyList)
        let adDomains = [
            "doubleclick\\.net", "googlesyndication\\.com", "googleadservices\\.com",
            "adservice\\.google\\.", "2mdn\\.net", "imasdk\\.googleapis\\.com",
            "amazon-adsystem\\.com", "adnxs\\.com", "criteo\\.com", "criteo\\.net",
            "outbrain\\.com", "taboola\\.com", "pubmatic\\.com", "rubiconproject\\.com",
            "openx\\.net", "casalemedia\\.com", "mediavine\\.com", "adthrive\\.com",
            "moatads\\.com", "doubleverify\\.com", "ads-twitter\\.com",
            "adcolony\\.com", "applovin\\.com", "unityads\\.unity3d\\.com",
            "youtube\\.com/pagead/", "youtube\\.com/api/stats/ads", "youtube\\.com/ptracking",
            "google\\.com/pagead/", "ads\\.youtube\\.com", "revcontent\\.com",
            "mgid\\.com", "bidswitch\\.net", "smartadserver\\.com", "teads\\.tv",
            "spotxchange\\.com", "yieldmo\\.com", "sharethrough\\.com", "indexww\\.com"
        ]
        for dom in adDomains {
            addBlockRule(urlFilter: "^https?://([^/]+\\.)?\(dom)")
        }
        
        // 2. Trackers & Telemetry (EasyPrivacy)
        if blockTrackersAndAnalytics {
            let trackerDomains = [
                "google-analytics\\.com", "googletagmanager\\.com", "connect\\.facebook\\.net",
                "facebook\\.com/tr", "scorecardresearch\\.com", "quantserve\\.com",
                "hotjar\\.com", "mixpanel\\.com", "amplitude\\.com", "chartbeat\\.com",
                "omtrdc\\.net", "demdex\\.net", "krxd\\.net", "bluekai\\.com",
                "tiktok\\.com/i18n/pixel", "analytics\\.twitter\\.com", "clarity\\.ms",
                "segment\\.io", "segment\\.com", "fullstory\\.com", "mouseflow\\.com"
            ]
            for dom in trackerDomains {
                addBlockRule(urlFilter: "^https?://([^/]+\\.)?\(dom)")
            }
        }
        
        // 3. User Custom Blocked Domains
        for custom in customBlockedDomains {
            let clean = custom.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            let escaped = NSRegularExpression.escapedPattern(for: clean)
            addBlockRule(urlFilter: "^https?://([^/]+\\.)?\(escaped)")
        }
        
        // 4. uBlock Cosmetic Element Hiding (CSS display-none)
        let cosmeticSelectors = [
            ".adsbygoogle",
            "[id^=\"google_ads_\"]",
            "[id^=\"div-gpt-ad\"]",
            ".ytd-ad-slot-renderer",
            "ytd-ad-slot-renderer",
            "ytd-promoted-sparkles-web-renderer",
            "ytd-display-ad-renderer",
            "#masthead-ad",
            "#player-ads",
            ".ytp-ad-overlay-container",
            ".ytp-ad-text-overlay",
            "[class*=\"sponsored-banner\"]",
            "[data-ad-slot]"
        ]
        var cosmeticTrigger: [String: Any] = ["url-filter": ".*"]
        if !unlessTop.isEmpty {
            cosmeticTrigger["unless-top-url"] = unlessTop.map { ".*\\Q\($0)\\E.*" }
        }
        rules.append([
            "trigger": cosmeticTrigger,
            "action": [
                "type": "css-display-none",
                "selector": cosmeticSelectors.joined(separator: ", ")
            ]
        ])
        
        return rules
    }
    
    private func saveUserscripts() {
        if let data = try? JSONEncoder().encode(userscripts) {
            defaults.set(data, forKey: "zen.userscripts.v1")
        }
    }
    
    // Direct touch long-press on links -> opens Zen Glance without iOS native link popup
    // Option+Click -> opens Zen Glance; Cmd+Option+Click -> opens Split View
    private static let zenTouchGlanceScript = """
    (function() {
        if (typeof window.__zenTouchGlanceEnabled === 'undefined') {
            window.__zenTouchGlanceEnabled = true;
        }
        const s = document.createElement('style');
        s.textContent = 'a, a * { -webkit-touch-callout: none !important; }';
        (document.head || document.documentElement).appendChild(s);
        let timer = null;
        let triggered = false;
        let startX = 0, startY = 0;
        document.addEventListener('touchstart', function(e) {
            if (!window.__zenTouchGlanceEnabled || e.touches.length !== 1) return;
            const link = e.target.closest ? e.target.closest('a[href]') : null;
            if (!link || !link.href || link.href.startsWith('javascript:')) return;
            triggered = false;
            startX = e.touches[0].clientX;
            startY = e.touches[0].clientY;
            clearTimeout(timer);
            timer = setTimeout(function() {
                triggered = true;
                if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.zenGlance) {
                    window.webkit.messageHandlers.zenGlance.postMessage({ type: 'touchGlance', url: link.href });
                }
            }, 420);
        }, { passive: true, capture: true });
        document.addEventListener('touchmove', function(e) {
            if (!timer || e.touches.length !== 1) return;
            if (Math.hypot(e.touches[0].clientX - startX, e.touches[0].clientY - startY) > 12) {
                clearTimeout(timer);
                timer = null;
            }
        }, { passive: true, capture: true });
        document.addEventListener('touchend', function(e) {
            clearTimeout(timer);
            timer = null;
            if (triggered) {
                e.preventDefault();
                e.stopPropagation();
                triggered = false;
            }
        }, { passive: false, capture: true });
        document.addEventListener('touchcancel', function() {
            clearTimeout(timer);
            timer = null;
            triggered = false;
        }, { passive: true, capture: true });
        document.addEventListener('click', function(e) {
            const link = e.target.closest ? e.target.closest('a[href]') : null;
            if (!link || !link.href || link.href.startsWith('javascript:')) return;
            if (e.altKey) {
                e.preventDefault();
                e.stopPropagation();
                if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.zenGlance) {
                    window.webkit.messageHandlers.zenGlance.postMessage({
                        type: e.metaKey ? 'split' : 'glance',
                        url: link.href
                    });
                }
            }
        }, { passive: false, capture: true });
    })();
    """
    
    // uBlock Cosmetic & YouTube Video Ad-Skipper
    private static let uBlockCosmeticAndYouTubeScript = """
    (function() {
        if (!location.hostname.includes('youtube.com')) return;
        const skipAd = () => {
            const player = document.querySelector('#movie_player');
            const video = document.querySelector('video.html5-main-video');
            const adShowing = player && (player.classList.contains('ad-showing') || player.classList.contains('ad-interrupting'));
            if (adShowing && video) {
                video.muted = true;
                if (isFinite(video.duration) && video.duration > 0) {
                    video.currentTime = video.duration;
                }
            }
            const skipBtn = document.querySelector('.ytp-ad-skip-button, .ytp-skip-ad-button, .ytp-ad-skip-button-modern');
            if (skipBtn) skipBtn.click();
        };
        const observer = new MutationObserver(skipAd);
        if (document.documentElement) {
            observer.observe(document.documentElement, { childList: true, subtree: true });
        }
        setInterval(skipAd, 500);
    })();
    """
    
    // Simple built-in recommended userscripts (1-tap install)
    public static let recommendedUserscripts: [ZenUserscript] = [
        ZenUserscript(
            name: "Anti-Cookie Popup",
            matchPattern: "*",
            source: """
            (function() {
                const css = `[id*="cookie"], [class*="cookie-banner"], [class*="consent"], #onetrust-banner-sdk, .fc-consent-root { display: none !important; }`;
                const s = document.createElement('style');
                s.textContent = css;
                (document.head || document.documentElement).appendChild(s);
            })();
            """
        ),
        ZenUserscript(
            name: "YouTube Anti-Shorts",
            matchPattern: "youtube.com",
            source: """
            (function() {
                const css = `ytd-rich-shelf-renderer[is-shorts], ytd-reel-shelf-renderer, a[title="Shorts"] { display: none !important; }`;
                const s = document.createElement('style');
                s.textContent = css;
                (document.head || document.documentElement).appendChild(s);
            })();
            """
        ),
        ZenUserscript(
            name: "Sblocca Copia & Tasto Destro",
            matchPattern: "*",
            source: """
            (function() {
                ['copy', 'cut', 'paste', 'contextmenu', 'selectstart'].forEach(ev => {
                    document.addEventListener(ev, e => e.stopPropagation(), true);
                });
                const s = document.createElement('style');
                s.textContent = `* { -webkit-user-select: text !important; user-select: text !important; }`;
                (document.head || document.documentElement).appendChild(s);
            })();
            """
        )
    ]
}
