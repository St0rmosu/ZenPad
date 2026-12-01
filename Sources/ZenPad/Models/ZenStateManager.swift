import SwiftUI
import Combine
import WebKit
#if canImport(UIKit)
import UIKit
#endif

public enum SidebarMode: Hashable {
    case expanded   // 211px with titles, favicons, actions
    case compact    // 56px icons-only mode
    case hidden     // Clean full-screen view
}

public enum SplitOrientation: Hashable {
    case vertical   // Side-by-side
    case horizontal // Top-and-bottom
}

public enum PinnedCloseBehavior: String, CaseIterable, Identifiable {
    case resetUnloadSwitch = "reset-unload-switch"
    case unloadSwitch = "unload-switch"
    case switchOnly = "switch"
    
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .resetUnloadSwitch: return "Ripristina URL e scarica memoria"
        case .unloadSwitch: return "Scarica memoria (Unload)"
        case .switchOnly: return "Passa solo alla successiva"
        }
    }
}

public enum ZenToolbarLayout: String, CaseIterable, Identifiable {
    case single = "single"
    case multiple = "multiple"
    case collapsed = "collapsed"
    public var id: String { rawValue }
}

public enum ZenAppearanceMode: String, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case dark = "dark"
    public var id: String { rawValue }
    
    public var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
    
    #if canImport(UIKit)
    public var uiInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }
    #endif
}

public enum ZenAccentSource: String, CaseIterable, Identifiable {
    case ipadSystem = "ipadSystem"
    case matugenGold = "matugenGold"
    case custom = "custom"
    
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .ipadSystem: return "Sistema iPad"
        case .matugenGold: return "Oro Matugen"
        case .custom: return "Personalizzato"
        }
    }
}

public enum TrackingProtectionLevel: String, CaseIterable, Identifiable {
    case standard = "standard"
    case strict = "strict"
    public var id: String { rawValue }
}

public enum ZenStuffSection: String, CaseIterable, Identifiable {
    case routing = "Routing"
    case media = "Media"
    case downloads = "Downloads"
    case boosts = "Boosts"
    case spaces = "Spaces"
    case history = "History"
    
    public var id: String { rawValue }
    public var icon: String {
        switch self {
        case .routing: return "arrow.triangle.branch"
        case .media: return "photo.on.rectangle.angled"
        case .downloads: return "arrow.down.circle"
        case .boosts: return "wand.and.stars"
        case .spaces: return "square.stack"
        case .history: return "archivebox"
        }
    }
}

public struct ZenRouteRule: Identifiable, Hashable, Codable {
    public let id: UUID
    public var pattern: String
    public var workspaceId: UUID
    
    public init(id: UUID = UUID(), pattern: String, workspaceId: UUID) {
        self.id = id
        self.pattern = pattern
        self.workspaceId = workspaceId
    }
}

public struct ZenDownloadItem: Identifiable, Hashable, Codable {
    public let id: UUID
    public var filename: String
    public var sizeText: String
    public var sourceHost: String
    public var dateText: String
    public var url: URL?
    
    public init(id: UUID = UUID(), filename: String, sizeText: String, sourceHost: String, dateText: String, url: URL? = nil) {
        self.id = id
        self.filename = filename
        self.sizeText = sizeText
        self.sourceHost = sourceHost
        self.dateText = dateText
        self.url = url
    }
}

public struct ZenBoostItem: Identifiable, Hashable, Codable {
    public let id: UUID
    public var title: String
    public var domain: String
    public var isEnabled: Bool
    
    public init(id: UUID = UUID(), title: String, domain: String, isEnabled: Bool = true) {
        self.id = id
        self.title = title
        self.domain = domain
        self.isEnabled = isEnabled
    }
}

public struct ZenHistoryEntry: Identifiable, Hashable, Codable {
    public let id: UUID
    public var title: String
    public var url: URL
    public var visitedAt: Date
    
    public init(id: UUID = UUID(), title: String, url: URL, visitedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.url = url
        self.visitedAt = visitedAt
    }
}

public struct ZenMediaItem: Identifiable, Hashable, Codable {
    public let id: UUID
    public var title: String
    public var subtitle: String
    public var systemIcon: String
    public var url: URL?
    
    public init(id: UUID = UUID(), title: String, subtitle: String, systemIcon: String, url: URL? = nil) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.systemIcon = systemIcon
        self.url = url
    }
}

private struct ZenPersistedState: Codable {
    var workspaces: [ZenWorkspace]
    var activeWorkspaceId: UUID
    var allTabs: [UUID: ZenTab]
    var folderExpansionState: [String: Bool]
    var workspaceFolders: [UUID: [String]]?
    var routeRules: [ZenRouteRule]
    var defaultExternalRoute: String
    var boosts: [ZenBoostItem]
    var browsingHistory: [ZenHistoryEntry]
    var downloads: [ZenDownloadItem]
    var mediaItems: [ZenMediaItem]
}

@MainActor
public class ZenStateManager: NSObject, ObservableObject, WKUIDelegate, WKNavigationDelegate, WKScriptMessageHandler {
    public static let shared = ZenStateManager()
    
    // MARK: - Workspaces & Tabs
    private var isRestoringState: Bool = false
    @Published public var workspaces: [ZenWorkspace] = [] { didSet { scheduleSaveState() } }
    @Published public var activeWorkspaceId: UUID { didSet { scheduleSaveState() } }
    @Published public var allTabs: [UUID: ZenTab] = [:] { didSet { scheduleSaveState() } }
    @Published public var closedTabsHistory: [ZenTab] = []
    @Published public var folderExpansionState: [String: Bool] = [:] { didSet { scheduleSaveState() } }
    @Published public var workspaceFolders: [UUID: [String]] = [:] { didSet { scheduleSaveState() } }
    
    // MARK: - UI & Sidebar
    @Published public var sidebarMode: SidebarMode = .expanded
    @Published public var isSidebarHovered: Bool = false
    @Published public var omnibarText: String = ""
    @Published public var isOmnibarActive: Bool = false
    @Published public var isOmnibarFocused: Bool = false
    @Published public var isMainMenuOpen: Bool = false
    @Published public var isSiteControlsOpen: Bool = false
    @Published public var glanceURL: URL? = nil
    @Published public var isFindBarOpen: Bool = false
    @Published public var findQuery: String = ""
    @Published public var pageZoom: Double = 1.0
    @Published public var showCopiedURLToast: Bool = false
    @Published public var toastMessage: String? = nil
    @Published public var isHardwareKeyboardActive: Bool = false
    @Published public var isTouchDrawerOpen: Bool = false
    @Published public var hiddenStuffSections: Set<String> = [] {
        didSet {
            defaults.set(Array(hiddenStuffSections), forKey: "zen.hiddenStuffSections")
        }
    }
    @Published public var isSettingsOpen: Bool = false
    @Published public var isStuffPanelOpen: Bool = false
    @Published public var selectedStuffSection: ZenStuffSection = .spaces
    
    // MARK: - Stuff Drawer Data (Routing, Media, Downloads, Boosts, Spaces, History)
    @Published public var routeRules: [ZenRouteRule] = [] { didSet { scheduleSaveState() } }
    @Published public var defaultExternalRoute: String = "Most recent space" { didSet { scheduleSaveState() } }
    @Published public var downloads: [ZenDownloadItem] = [] { didSet { scheduleSaveState() } }
    @Published public var boosts: [ZenBoostItem] = [] { didSet { scheduleSaveState() } }
    @Published public var browsingHistory: [ZenHistoryEntry] = [] { didSet { scheduleSaveState() } }
    @Published public var mediaItems: [ZenMediaItem] = [] { didSet { scheduleSaveState() } }
    
    // MARK: - Settings Preferences (Persisted in UserDefaults)
    private let defaults = UserDefaults.standard
    
    @Published public var defaultSearchEngine: String {
        didSet { defaults.set(defaultSearchEngine, forKey: "zen.searchEngine") }
    }
    @Published public var searchSuggestionsEnabled: Bool {
        didSet { defaults.set(searchSuggestionsEnabled, forKey: "zen.searchSuggestions") }
    }
    @Published public var showBackgroundGrain: Bool {
        didSet { defaults.set(showBackgroundGrain, forKey: "zen.showGrain") }
    }
    @Published public var appearanceMode: ZenAppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: "zen.appearanceMode")
            applyAppearanceToWebViews()
        }
    }
    @Published public var accentSource: ZenAccentSource {
        didSet { defaults.set(accentSource.rawValue, forKey: "zen.accentSource") }
    }
    @Published public var customAccentColor: Color {
        didSet { saveCustomColor(customAccentColor) }
    }
    @Published public var toolbarLayout: ZenToolbarLayout {
        didSet {
            defaults.set(toolbarLayout.rawValue, forKey: "zen.toolbarLayout")
            withAnimation(ZenTokens.springAnimation) {
                switch toolbarLayout {
                case .single, .multiple:
                    sidebarMode = .expanded
                case .collapsed:
                    sidebarMode = .compact
                }
            }
        }
    }
    @Published public var tabsOnRight: Bool {
        didSet { defaults.set(tabsOnRight, forKey: "zen.tabsOnRight") }
    }
    @Published public var showNewTabButtonInSidebar: Bool {
        didSet { defaults.set(showNewTabButtonInSidebar, forKey: "zen.showNewTabInSidebar") }
    }
    @Published public var showNewTabButtonAtTop: Bool {
        didSet { defaults.set(showNewTabButtonAtTop, forKey: "zen.showNewTabAtTop") }
    }
    @Published public var sidebarWidth: CGFloat {
        didSet { defaults.set(Double(sidebarWidth), forKey: "zen.sidebarWidth") }
    }
    @Published public var restorePinnedTabsToPinnedUrl: Bool {
        didSet { defaults.set(restorePinnedTabsToPinnedUrl, forKey: "zen.restorePinnedUrl") }
    }
    @Published public var pinnedCloseBehavior: PinnedCloseBehavior {
        didSet { defaults.set(pinnedCloseBehavior.rawValue, forKey: "zen.pinnedCloseBehavior") }
    }
    @Published public var separateEssentials: Bool {
        didSet { defaults.set(separateEssentials, forKey: "zen.separateEssentials") }
    }
    @Published public var openLinksInNewTab: Bool {
        didSet { defaults.set(openLinksInNewTab, forKey: "zen.openLinksInNewTab") }
    }
    @Published public var switchToNewTabOnOpen: Bool {
        didSet { defaults.set(switchToNewTabOnOpen, forKey: "zen.switchToNewTabOnOpen") }
    }
    @Published public var selectRecentlyUsedOnClose: Bool {
        didSet { defaults.set(selectRecentlyUsedOnClose, forKey: "zen.selectRecentlyUsedOnClose") }
    }
    @Published public var showTabFolders: Bool {
        didSet { defaults.set(showTabFolders, forKey: "zen.showTabFolders") }
    }
    @Published public var roundedWebCorners: Bool {
        didSet { defaults.set(roundedWebCorners, forKey: "zen.roundedWebCorners") }
    }
    @Published public var floatingCardPadding: Bool {
        didSet { defaults.set(floatingCardPadding, forKey: "zen.floatingCardPadding") }
    }
    @Published public var trackingProtectionLevel: TrackingProtectionLevel {
        didSet { defaults.set(trackingProtectionLevel.rawValue, forKey: "zen.trackingProtection") }
    }
    @Published public var smoothScrolling: Bool {
        didSet {
            defaults.set(smoothScrolling, forKey: "zen.smoothScrolling")
            applyScrollSettingsToWebViews()
        }
    }
    @Published public var allowPiP: Bool {
        didSet { defaults.set(allowPiP, forKey: "zen.allowPiP") }
    }
    @Published public var hapticFeedback: Bool {
        didSet { defaults.set(hapticFeedback, forKey: "zen.hapticFeedback") }
    }
    @Published public var forceDarkBoostAllSites: Bool {
        didSet {
            defaults.set(forceDarkBoostAllSites, forKey: "zen.forceDarkBoostAll")
            reapplyBoostsToAllWebViews()
        }
    }
    @Published public var betterUnloadedTabs: Bool {
        didSet { defaults.set(betterUnloadedTabs, forKey: "zen.betterUnloadedTabs") }
    }
    
    // MARK: - Split View
    @Published public var isSplitViewActive: Bool = false
    @Published public var secondaryTabId: UUID? = nil
    @Published public var splitOrientation: SplitOrientation = .vertical
    @Published public var splitRatio: CGFloat = 0.5
    
    // MARK: - Internal WebView Pool & Observers
    private var webViewPool: [UUID: WKWebView] = [:]
    private var webViewObservers: [UUID: [NSKeyValueObservation]] = [:]
    
    public override init() {
        // Load persisted preferences before super.init()
        let d = UserDefaults.standard
        self.defaultSearchEngine = d.string(forKey: "zen.searchEngine") ?? "DuckDuckGo"
        self.searchSuggestionsEnabled = d.object(forKey: "zen.searchSuggestions") as? Bool ?? true
        self.showBackgroundGrain = d.object(forKey: "zen.showGrain") as? Bool ?? true
        self.appearanceMode = ZenAppearanceMode(rawValue: d.string(forKey: "zen.appearanceMode") ?? "") ?? .system
        self.accentSource = ZenAccentSource(rawValue: d.string(forKey: "zen.accentSource") ?? "") ?? .matugenGold
        self.customAccentColor = Self.loadCustomColor(from: d) ?? ZenTokens.matugenGold
        self.toolbarLayout = ZenToolbarLayout(rawValue: d.string(forKey: "zen.toolbarLayout") ?? "") ?? .single
        self.tabsOnRight = d.object(forKey: "zen.tabsOnRight") as? Bool ?? false
        self.showNewTabButtonInSidebar = d.object(forKey: "zen.showNewTabInSidebar") as? Bool ?? true
        self.showNewTabButtonAtTop = d.object(forKey: "zen.showNewTabAtTop") as? Bool ?? false
        let savedWidth = d.double(forKey: "zen.sidebarWidth")
        self.sidebarWidth = savedWidth > 0 ? CGFloat(savedWidth) : ZenTokens.sidebarExpandedWidth
        self.restorePinnedTabsToPinnedUrl = d.object(forKey: "zen.restorePinnedUrl") as? Bool ?? true
        self.pinnedCloseBehavior = PinnedCloseBehavior(rawValue: d.string(forKey: "zen.pinnedCloseBehavior") ?? "") ?? .resetUnloadSwitch
        self.separateEssentials = d.object(forKey: "zen.separateEssentials") as? Bool ?? false
        self.openLinksInNewTab = d.object(forKey: "zen.openLinksInNewTab") as? Bool ?? true
        self.switchToNewTabOnOpen = d.object(forKey: "zen.switchToNewTabOnOpen") as? Bool ?? true
        self.selectRecentlyUsedOnClose = d.object(forKey: "zen.selectRecentlyUsedOnClose") as? Bool ?? true
        self.showTabFolders = d.object(forKey: "zen.showTabFolders") as? Bool ?? true
        self.roundedWebCorners = d.object(forKey: "zen.roundedWebCorners") as? Bool ?? true
        self.floatingCardPadding = d.object(forKey: "zen.floatingCardPadding") as? Bool ?? true
        self.trackingProtectionLevel = TrackingProtectionLevel(rawValue: d.string(forKey: "zen.trackingProtection") ?? "") ?? .standard
        self.smoothScrolling = d.object(forKey: "zen.smoothScrolling") as? Bool ?? true
        self.allowPiP = d.object(forKey: "zen.allowPiP") as? Bool ?? true
        self.hapticFeedback = d.object(forKey: "zen.hapticFeedback") as? Bool ?? true
        self.forceDarkBoostAllSites = d.object(forKey: "zen.forceDarkBoostAll") as? Bool ?? false
        self.betterUnloadedTabs = d.object(forKey: "zen.betterUnloadedTabs") as? Bool ?? true
        if let savedHidden = d.stringArray(forKey: "zen.hiddenStuffSections") {
            self.hiddenStuffSections = Set(savedHidden)
        }
        
        let fallbackWs = ZenWorkspace(name: "Lollo Casalingo", iconEmoji: "🌱", iconSystemName: "leaf.fill", accentColor: ZenTokens.matugenGold)
        self.workspaces = [fallbackWs]
        self.activeWorkspaceId = fallbackWs.id
        
        super.init()
        
        if self.toolbarLayout == .collapsed {
            self.sidebarMode = .compact
        }
        
        if !loadWorkspaceState() {
            let wsLollo = ZenWorkspace(name: "Lollo Casalingo", iconEmoji: "🌱", iconSystemName: "leaf.fill", accentColor: ZenTokens.matugenGold)
            let wsUniBA = ZenWorkspace(name: "Lollo Scolastico", iconEmoji: "🎒", iconSystemName: "backpack.fill", accentColor: Color(red: 59/255, green: 130/255, blue: 246/255))
            
            let pinYT = ZenTab(url: URL(string: "https://youtube.com")!, title: "YouTube", isPinned: true, isEssential: true, workspaceId: wsLollo.id)
            let pinGH = ZenTab(url: URL(string: "https://github.com")!, title: "GitHub", isPinned: true, isEssential: true, workspaceId: wsLollo.id)
            let pinMusic = ZenTab(url: URL(string: "https://music.youtube.com")!, title: "YouTube Music", isPinned: true, isEssential: true, workspaceId: wsLollo.id)
            let pinGmail = ZenTab(url: URL(string: "https://mail.google.com")!, title: "Gmail", isPinned: true, isEssential: true, workspaceId: wsLollo.id)
            let pinDrive = ZenTab(url: URL(string: "https://drive.google.com")!, title: "Google Drive", isPinned: true, isEssential: true, workspaceId: wsLollo.id)
            
            let initialEssentials = [pinYT, pinGH, pinMusic, pinGmail, pinDrive]
            self.isRestoringState = true
            self.allTabs = Dictionary(uniqueKeysWithValues: initialEssentials.map { ($0.id, $0) })
            self.workspaces = [
                ZenWorkspace(id: wsLollo.id, name: wsLollo.name, iconEmoji: wsLollo.iconEmoji, iconSystemName: wsLollo.iconSystemName, accentColor: wsLollo.accentColor, tabIds: initialEssentials.map { $0.id }, activeTabId: nil),
                wsUniBA
            ]
            self.activeWorkspaceId = wsLollo.id
            self.isRestoringState = false
            saveWorkspaceState()
        }
        self.omnibarText = ""
    }
    
    // MARK: - Dynamic Accent Color (iPadOS System / Matugen / Custom)
    public var tintOverride: Color? {
        switch accentSource {
        case .ipadSystem:
            return nil // Lascia gestire il tint nativo a iPadOS
        case .matugenGold:
            return ZenTokens.matugenGold
        case .custom:
            return customAccentColor
        }
    }
    
    public var activeAccentColor: Color {
        switch accentSource {
        case .ipadSystem:
            return Color.accentColor
        case .matugenGold:
            return ZenTokens.matugenGold
        case .custom:
            return customAccentColor
        }
    }
    
    // MARK: - Computed Properties
    public var currentWorkspace: ZenWorkspace {
        workspaces.first(where: { $0.id == activeWorkspaceId }) ?? workspaces[0]
    }
    
    public var currentTabs: [ZenTab] {
        currentWorkspace.tabIds.compactMap { allTabs[$0] }
    }
    
    public var pinnedTabs: [ZenTab] {
        essentialTabs
    }
    
    public var essentialTabs: [ZenTab] {
        if separateEssentials {
            return currentTabs.filter { $0.isEssential }
        } else {
            var result: [ZenTab] = []
            for ws in workspaces {
                for id in ws.tabIds {
                    if let t = allTabs[id], t.isEssential, !result.contains(where: { $0.id == t.id }) {
                        result.append(t)
                    }
                }
            }
            return result
        }
    }
    
    public var pinnedListTabs: [ZenTab] {
        currentTabs.filter { $0.isPinned && !$0.isEssential && $0.folderName == nil }
    }
    
    public var folderNames: [String] {
        guard showTabFolders else { return [] }
        var seen: [String] = []
        for f in (workspaceFolders[activeWorkspaceId] ?? []) {
            if !seen.contains(f) {
                seen.append(f)
            }
        }
        for tab in currentTabs {
            if let f = tab.folderName, !seen.contains(f) {
                seen.append(f)
            }
        }
        return seen
    }
    
    public func tabs(inFolder name: String) -> [ZenTab] {
        currentTabs.filter { $0.folderName == name }
    }
    
    public var folderTabs: [ZenTab] {
        guard showTabFolders else { return [] }
        return currentTabs.filter { !$0.isPinned && $0.folderName != nil }
    }
    
    public var unpinnedTabs: [ZenTab] {
        if showTabFolders {
            return currentTabs.filter { !$0.isPinned && $0.folderName == nil && $0.url.absoluteString != "about:blank" }
        } else {
            return currentTabs.filter { !$0.isPinned && $0.url.absoluteString != "about:blank" }
        }
    }
    
    public var activeTab: ZenTab? {
        guard let id = currentWorkspace.activeTabId else { return nil }
        return allTabs[id]
    }
    
    public var secondaryTab: ZenTab? {
        guard isSplitViewActive, let id = secondaryTabId else { return nil }
        return allTabs[id]
    }
    
    public var effectiveSidebarWidth: CGFloat {
        if !isHardwareKeyboardActive {
            return isTouchDrawerOpen ? sidebarWidth : 0
        }
        switch sidebarMode {
        case .expanded:
            return sidebarWidth
        case .compact:
            return isSidebarHovered ? sidebarWidth : ZenTokens.sidebarCompactWidth
        case .hidden:
            return 0
        }
    }
    
    // MARK: - Folder Toggle
    public func toggleFolder(_ name: String) {
        let current = folderExpansionState[name] ?? true
        folderExpansionState[name] = !current
    }
    
    public func isFolderOpen(_ name: String) -> Bool {
        return folderExpansionState[name] ?? true
    }
    
    // MARK: - Stuff Drawer Actions (Routing, Media, Downloads, Boosts, Spaces, History)
    public func toggleStuffPanel() {
        triggerHaptic()
        withAnimation(ZenTokens.springAnimation) {
            isStuffPanelOpen.toggle()
        }
    }
    
    public func addRouteRule(pattern: String, workspaceId: UUID) {
        let clean = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        routeRules.insert(ZenRouteRule(pattern: clean, workspaceId: workspaceId), at: 0)
    }
    
    public func deleteRouteRule(_ id: UUID) {
        routeRules.removeAll { $0.id == id }
    }
    
    public func toggleBoost(_ id: UUID) {
        if let idx = boosts.firstIndex(where: { $0.id == id }) {
            boosts[idx].isEnabled.toggle()
            reapplyBoostsToAllWebViews()
        }
    }
    
    private func reapplyBoostsToAllWebViews() {
        for (_, wv) in webViewPool {
            applyBoostIfNeeded(to: wv)
        }
    }
    
    private func applyBoostIfNeeded(to wv: WKWebView) {
        let host = wv.url?.host ?? ""
        let siteBoostActive = boosts.contains { $0.isEnabled && !host.isEmpty && host.localizedCaseInsensitiveContains($0.domain) }
        if forceDarkBoostAllSites || siteBoostActive {
            let js = """
            (function(){
                var bg = getComputedStyle(document.body || document.documentElement).backgroundColor;
                var m = bg.match(/\\d+/g);
                var isLight = true;
                if (m && m.length >= 3) {
                    var lum = (0.299 * +m[0] + 0.587 * +m[1] + 0.114 * +m[2]) / 255;
                    var alpha = m.length >= 4 ? parseFloat(m[3]) : 1;
                    if (alpha > 0.1 && lum < 0.4) isLight = false;
                }
                var s = document.getElementById('zen-boost-style');
                if (!s) { s = document.createElement('style'); s.id = 'zen-boost-style'; (document.head || document.documentElement).appendChild(s); }
                if (isLight) {
                    s.textContent = 'html { filter: invert(0.92) hue-rotate(180deg) !important; background: #121212 !important; } img, video, picture, canvas, [style*="background-image"] { filter: invert(1) hue-rotate(180deg) !important; }';
                } else {
                    s.textContent = '::selection { background: rgba(222,161,54,0.35) !important; }';
                }
            })();
            """
            wv.evaluateJavaScript(js, completionHandler: nil)
        } else {
            wv.evaluateJavaScript("document.getElementById('zen-boost-style')?.remove();", completionHandler: nil)
        }
    }
    
    public func deleteBoost(_ id: UUID) {
        boosts.removeAll { $0.id == id }
    }
    
    public func addBoostForActiveSite() {
        let host = activeTab?.url.host ?? "example.com"
        boosts.insert(ZenBoostItem(title: "My Boost", domain: host, isEnabled: true), at: 0)
    }
    
    public func createSpace(name: String, emoji: String = "✨") {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let ws = ZenWorkspace(name: clean, iconEmoji: emoji, iconSystemName: "sparkles", accentColor: ZenTokens.matugenGold)
        workspaces.append(ws)
        switchWorkspace(to: ws.id)
    }
    
    public func deleteHistoryEntry(_ id: UUID) {
        browsingHistory.removeAll { $0.id == id }
    }
    
    public func openURLFromStuff(_ url: URL) {
        createTab(url: url, switchToNew: true)
        withAnimation(ZenTokens.springAnimation) {
            isStuffPanelOpen = false
        }
    }
    
    // MARK: - Haptics & Appearance Sync
    public func triggerHaptic() {
        #if canImport(UIKit)
        guard hapticFeedback else { return }
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
        #endif
    }
    
    private func applyAppearanceToWebViews() {
        #if canImport(UIKit)
        let style = appearanceMode.uiInterfaceStyle
        for wv in webViewPool.values {
            wv.overrideUserInterfaceStyle = style
        }
        #endif
    }
    
    private func applyScrollSettingsToWebViews() {
        #if canImport(UIKit)
        let rate: UIScrollView.DecelerationRate = smoothScrolling ? .normal : .fast
        for wv in webViewPool.values {
            wv.scrollView.decelerationRate = rate
        }
        #endif
    }
    
    public func clearWebsiteData(completion: @escaping () -> Void) {
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) {
            DispatchQueue.main.async {
                completion()
            }
        }
    }
    
    // MARK: - WebView Pool & Lifecycle
    public func getOrCreateWebView(for tabId: UUID) -> WKWebView {
        if let existing = webViewPool[tabId] {
            return existing
        }
        
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = allowPiP
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(self, name: "zenGlance")
        
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = isHardwareKeyboardActive
        webView.uiDelegate = self
        webView.navigationDelegate = self
        ZenAdBlockEngine.shared.apply(to: webView, pageURL: allTabs[tabId]?.url)
        #if canImport(UIKit)
        webView.overrideUserInterfaceStyle = appearanceMode.uiInterfaceStyle
        webView.scrollView.decelerationRate = smoothScrolling ? .normal : .fast
        webView.isOpaque = true
        webView.backgroundColor = .systemBackground
        #endif
        
        if let tab = allTabs[tabId], tab.url.absoluteString != "about:blank" {
            webView.load(URLRequest(url: tab.url))
        }
        
        var observers: [NSKeyValueObservation] = []
        
        let titleObs = webView.observe(\.title, options: [.new]) { [weak self] wv, _ in
            DispatchQueue.main.async {
                guard let self = self, let title = wv.title, !title.isEmpty else { return }
                if var tab = self.allTabs[tabId] {
                    tab.title = title
                    self.allTabs[tabId] = tab
                }
            }
        }
        observers.append(titleObs)
        
        let urlObs = webView.observe(\.url, options: [.new]) { [weak self] wv, _ in
            DispatchQueue.main.async {
                guard let self = self, let newURL = wv.url else { return }
                if var tab = self.allTabs[tabId] {
                    tab.url = newURL
                    self.allTabs[tabId] = tab
                    if self.activeTab?.id == tabId {
                        self.omnibarText = newURL.absoluteString
                    }
                    if newURL.absoluteString != "about:blank" {
                        let title = tab.title.isEmpty ? (newURL.host ?? newURL.absoluteString) : tab.title
                        self.browsingHistory.removeAll { $0.url.absoluteString == newURL.absoluteString }
                        self.browsingHistory.insert(ZenHistoryEntry(title: title, url: newURL, visitedAt: Date()), at: 0)
                    }
                }
            }
        }
        observers.append(urlObs)
        
        let backObs = webView.observe(\.canGoBack, options: [.new]) { [weak self] wv, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if var tab = self.allTabs[tabId] {
                    tab.canGoBack = wv.canGoBack
                    self.allTabs[tabId] = tab
                }
            }
        }
        observers.append(backObs)
        
        let forwardObs = webView.observe(\.canGoForward, options: [.new]) { [weak self] wv, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if var tab = self.allTabs[tabId] {
                    tab.canGoForward = wv.canGoForward
                    self.allTabs[tabId] = tab
                }
            }
        }
        observers.append(forwardObs)
        
        let loadingObs = webView.observe(\.isLoading, options: [.new]) { [weak self] wv, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if var tab = self.allTabs[tabId] {
                    tab.isLoading = wv.isLoading
                    self.allTabs[tabId] = tab
                }
            }
        }
        observers.append(loadingObs)
        
        let progressObs = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if var tab = self.allTabs[tabId] {
                    tab.progress = wv.estimatedProgress
                    self.allTabs[tabId] = tab
                }
            }
        }
        observers.append(progressObs)
        
        webViewPool[tabId] = webView
        webViewObservers[tabId] = observers
        
        return webView
    }
    
    // MARK: - WKScriptMessageHandler (Direct Touch Long-Press & Option+Click -> Zen Glance / Split View)
    public func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "zenGlance" else { return }
        if let dict = message.body as? [String: Any],
           let href = dict["url"] as? String,
           let url = URL(string: href) {
            let actionType = dict["type"] as? String ?? "glance"
            if actionType == "split" {
                promoteGlanceToSplit(url: url)
            } else if actionType == "touchGlance" {
                if !isHardwareKeyboardActive {
                    openGlance(url: url)
                }
            } else {
                openGlance(url: url)
            }
        } else if let href = message.body as? String, let url = URL(string: href) {
            if !isHardwareKeyboardActive {
                openGlance(url: url)
            }
        }
    }
    
    // MARK: - WKNavigationDelegate
    public func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @MainActor @Sendable @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url {
            if url.absoluteString.lowercased().contains(".user.js") {
                decisionHandler(.cancel)
                installUserscriptFromURL(url)
                return
            }
            // Cmd + Option + Click (⌘⌥ + Click) opens link directly in Split View
            // Option + Click (⌥ + Click) opens link in Zen Glance
            if #available(iOS 18.4, *),
               navigationAction.navigationType == .linkActivated,
               navigationAction.modifierFlags.contains(.alternate) {
                decisionHandler(.cancel)
                if navigationAction.modifierFlags.contains(.command) {
                    promoteGlanceToSplit(url: url)
                } else {
                    openGlance(url: url)
                }
                return
            }
        }
        decisionHandler(.allow)
    }
    
    #if canImport(UIKit)
    // In Keyboard/Mouse mode (allowsLinkPreview == true), returning nil shows Apple's native Open/Copy/Share menu.
    public func webView(_ webView: WKWebView, contextMenuConfigurationForElement elementInfo: WKContextMenuElementInfo, completionHandler: @MainActor @Sendable @escaping (UIContextMenuConfiguration?) -> Void) {
        completionHandler(nil)
    }
    #endif
    
    private func installUserscriptFromURL(_ url: URL) {
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let source = String(data: data, encoding: .utf8), !source.isEmpty {
                    let fallback = url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: ".user", with: "")
                    let parsed = ZenUserscript.parseUserJS(source: source, fallbackName: fallback)
                    ZenAdBlockEngine.shared.userscripts.removeAll { $0.name == parsed.name }
                    ZenAdBlockEngine.shared.userscripts.insert(parsed, at: 0)
                    reapplyExtensionsToAllWebViews(reloadActive: true)
                    showToast("Installato: \(parsed.name)")
                }
            } catch {
                showToast("Errore download script")
            }
        }
    }
    
    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        applyBoostIfNeeded(to: webView)
    }
    
    public func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @MainActor @Sendable @escaping (WKNavigationResponsePolicy) -> Void) {
        if !navigationResponse.canShowMIMEType, let url = navigationResponse.response.url {
            let filename = navigationResponse.response.suggestedFilename ?? url.lastPathComponent
            let bytes = navigationResponse.response.expectedContentLength
            let sizeText = bytes > 0 ? ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) : "File"
            let host = url.host ?? "web"
            downloads.insert(ZenDownloadItem(filename: filename, sizeText: sizeText, sourceHost: host, dateText: "Oggi", url: url), at: 0)
            decisionHandler(.download)
            return
        }
        decisionHandler(.allow)
    }
    
    // MARK: - WKUIDelegate (Gestione link target="_blank" in nuove schede)
    public func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        if openLinksInNewTab {
            createTab(url: url, switchToNew: switchToNewTabOnOpen)
        } else {
            webView.load(navigationAction.request)
        }
        return nil
    }
    
    // MARK: - Navigation Controls
    public func goBack() {
        guard let activeId = currentWorkspace.activeTabId, let wv = webViewPool[activeId], wv.canGoBack else { return }
        triggerHaptic()
        wv.goBack()
    }
    
    public func goForward() {
        guard let activeId = currentWorkspace.activeTabId, let wv = webViewPool[activeId], wv.canGoForward else { return }
        triggerHaptic()
        wv.goForward()
    }
    
    public func reload() {
        guard let activeId = currentWorkspace.activeTabId, let wv = webViewPool[activeId] else { return }
        triggerHaptic()
        if wv.isLoading {
            wv.stopLoading()
        } else {
            wv.reload()
        }
    }
    
    public func goHome() {
        triggerHaptic()
        navigateActiveTab(to: searchHomeURL())
    }
    
    private func searchHomeURL() -> String {
        switch defaultSearchEngine {
        case "Google": return "https://www.google.com"
        case "Ecosia": return "https://www.ecosia.org"
        case "Bing": return "https://www.bing.com"
        default: return "https://duckduckgo.com"
        }
    }
    
    private func searchQueryURL(for query: String) -> URL {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let base: String
        switch defaultSearchEngine {
        case "Google": base = "https://www.google.com/search?q=\(encoded)"
        case "Ecosia": base = "https://www.ecosia.org/search?q=\(encoded)"
        case "Bing": base = "https://www.bing.com/search?q=\(encoded)"
        default: base = "https://duckduckgo.com/?q=\(encoded)"
        }
        return URL(string: base)!
    }
    
    public func navigateActiveTab(to rawInput: String) {
        let input = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }
        
        let destinationURL: URL
        if input.hasPrefix("http://") || input.hasPrefix("https://") {
            destinationURL = URL(string: input) ?? searchQueryURL(for: input)
        } else if input.contains(".") && !input.contains(" ") {
            destinationURL = URL(string: "https://\(input)")!
        } else {
            destinationURL = searchQueryURL(for: input)
        }
        
        // Check Zen Routing rules: if destination matches a route, switch to that Space
        if let host = destinationURL.host,
           let matchedRule = routeRules.first(where: { host.localizedCaseInsensitiveContains($0.pattern) }),
           matchedRule.workspaceId != activeWorkspaceId {
            switchWorkspace(to: matchedRule.workspaceId)
        }
        
        if let activeId = currentWorkspace.activeTabId {
            if var tab = allTabs[activeId] {
                tab.url = destinationURL
                tab.isUnloaded = false
                allTabs[activeId] = tab
            }
            let wv = getOrCreateWebView(for: activeId)
            wv.load(URLRequest(url: destinationURL))
        } else {
            createTab(url: destinationURL)
        }
    }
    
    // MARK: - Workspace Actions
    public func switchWorkspace(to id: UUID) {
        guard workspaces.contains(where: { $0.id == id }) else { return }
        triggerHaptic()
        withAnimation(ZenTokens.springAnimation) {
            self.activeWorkspaceId = id
            self.isSplitViewActive = false
            self.secondaryTabId = nil
            if let activeTab = self.activeTab {
                self.omnibarText = activeTab.url.absoluteString
            }
        }
    }
    
    public func switchWorkspace(byIndex index: Int) {
        guard index >= 0 && index < workspaces.count else { return }
        switchWorkspace(to: workspaces[index].id)
    }
    
    public func nextWorkspace() {
        guard let currentIdx = workspaces.firstIndex(where: { $0.id == activeWorkspaceId }) else { return }
        let nextIdx = (currentIdx + 1) % workspaces.count
        switchWorkspace(byIndex: nextIdx)
    }
    
    public func previousWorkspace() {
        guard let currentIdx = workspaces.firstIndex(where: { $0.id == activeWorkspaceId }) else { return }
        let prevIdx = (currentIdx - 1 + workspaces.count) % workspaces.count
        switchWorkspace(byIndex: prevIdx)
    }
    
    public func selectTabByIndex(_ index: Int) {
        let tabs = currentTabs
        guard index >= 0 && index < tabs.count else { return }
        selectTab(tabs[index].id)
    }
    
    public func selectLastTab() {
        let tabs = currentTabs
        guard let last = tabs.last else { return }
        selectTab(last.id)
    }
    
    public func nextTab() {
        let tabs = currentTabs
        guard tabs.count > 1, let activeId = currentWorkspace.activeTabId, let idx = tabs.firstIndex(where: { $0.id == activeId }) else { return }
        let nextIdx = (idx + 1) % tabs.count
        selectTab(tabs[nextIdx].id)
    }
    
    public func previousTab() {
        let tabs = currentTabs
        guard tabs.count > 1, let activeId = currentWorkspace.activeTabId, let idx = tabs.firstIndex(where: { $0.id == activeId }) else { return }
        let prevIdx = (idx - 1 + tabs.count) % tabs.count
        selectTab(tabs[prevIdx].id)
    }
    
    // MARK: - Tab Actions
    public func createTab(url: URL = URL(string: "about:blank")!, isPinned: Bool = false, switchToNew: Bool = true, focusSearch: Bool = true) {
        triggerHaptic()
        if url.absoluteString == "about:blank" {
            if switchToNew {
                self.omnibarText = ""
                if focusSearch {
                    self.isOmnibarFocused = true
                }
            }
            return
        }
        
        let tabTitle = url.host ?? url.absoluteString
        let newTab = ZenTab(url: url, title: tabTitle, isPinned: isPinned, workspaceId: activeWorkspaceId)
        allTabs[newTab.id] = newTab
        
        if let idx = workspaces.firstIndex(where: { $0.id == activeWorkspaceId }) {
            workspaces[idx].tabIds.append(newTab.id)
            if switchToNew {
                workspaces[idx].activeTabId = newTab.id
            }
        }
        
        _ = getOrCreateWebView(for: newTab.id)
        if switchToNew {
            self.omnibarText = url.absoluteString
            if focusSearch {
                self.isOmnibarFocused = false
            }
        }
    }
    
    public func selectTab(_ id: UUID) {
        guard allTabs[id] != nil else { return }
        triggerHaptic()
        
        if var tab = allTabs[id] {
            tab.lastAccessed = Date()
            if tab.isUnloaded {
                tab.isUnloaded = false
            }
            allTabs[id] = tab
        }
        
        guard let idx = workspaces.firstIndex(where: { $0.id == activeWorkspaceId }) else { return }
        withAnimation(ZenTokens.quickAnimation) {
            workspaces[idx].activeTabId = id
            if let tab = allTabs[id] {
                self.omnibarText = tab.url.absoluteString == "about:blank" ? "" : tab.url.absoluteString
            }
        }
        if let tab = allTabs[id], tab.url.absoluteString != "about:blank" {
            _ = getOrCreateWebView(for: id)
        }
    }
    
    public func closeTab(_ id: UUID) {
        guard let tab = allTabs[id] else { return }
        triggerHaptic()
        
        // ZEN BEHAVIOR: Pinned tabs and Essentials are NEVER removed!
        if tab.isPinned || tab.isEssential {
            unloadPinnedTab(id)
            return
        }
        
        guard let wsIdx = workspaces.firstIndex(where: { $0.id == activeWorkspaceId }) else { return }
        
        closedTabsHistory.append(tab)
        
        webViewObservers[id]?.forEach { $0.invalidate() }
        webViewObservers.removeValue(forKey: id)
        webViewPool.removeValue(forKey: id)
        
        workspaces[wsIdx].tabIds.removeAll(where: { $0 == id })
        allTabs.removeValue(forKey: id)
        
        if secondaryTabId == id {
            unsplit()
        }
        
        if workspaces[wsIdx].activeTabId == id {
            let remaining = workspaces[wsIdx].tabIds.compactMap { allTabs[$0] }.filter { !$0.isUnloaded }
            let nextTab: ZenTab?
            if selectRecentlyUsedOnClose {
                nextTab = remaining.max(by: { $0.lastAccessed < $1.lastAccessed })
            } else {
                nextTab = remaining.last
            }
            
            if let next = nextTab {
                workspaces[wsIdx].activeTabId = next.id
                self.omnibarText = next.url.absoluteString == "about:blank" ? "" : next.url.absoluteString
            } else {
                workspaces[wsIdx].activeTabId = nil
                self.omnibarText = ""
            }
        }
    }
    
    public func unloadPinnedTab(_ id: UUID) {
        guard var tab = allTabs[id], tab.isPinned || tab.isEssential else { return }
        
        if pinnedCloseBehavior != .switchOnly {
            // 1. Destroy and unload WKWebView to free RAM, CPU and kill audio/video
            webViewObservers[id]?.forEach { $0.invalidate() }
            webViewObservers.removeValue(forKey: id)
            webViewPool.removeValue(forKey: id)
            
            // 2. Mark as unloaded
            tab.isUnloaded = true
            tab.isLoading = false
            tab.progress = 0.0
        }
        
        // 3. Reset URL to initial pinned URL if configured
        if pinnedCloseBehavior == .resetUnloadSwitch || (pinnedCloseBehavior != .unloadSwitch && restorePinnedTabsToPinnedUrl) {
            if let initialURL = tab.initialPinnedURL {
                tab.url = initialURL
            }
        }
        allTabs[id] = tab
        
        // 4. Switch away to the next loaded/unpinned tab (or clean empty canvas so it stays unloaded)
        if currentWorkspace.activeTabId == id {
            let otherTabs = currentTabs.filter { $0.id != id }
            if let nextTab = otherTabs.first(where: { !$0.isPinned && !$0.isEssential }) ?? otherTabs.first(where: { !$0.isUnloaded }) {
                selectTab(nextTab.id)
            } else if let wsIdx = workspaces.firstIndex(where: { $0.id == activeWorkspaceId }) {
                workspaces[wsIdx].activeTabId = nil
                self.omnibarText = ""
            }
        }
    }
    
    public func resetPinnedTab(_ id: UUID) {
        guard var tab = allTabs[id], let initialURL = tab.initialPinnedURL else { return }
        tab.url = initialURL
        allTabs[id] = tab
        if let wv = webViewPool[id] {
            wv.load(URLRequest(url: initialURL))
        }
    }
    
    public func replacePinnedURLWithCurrent(_ id: UUID) {
        guard var tab = allTabs[id] else { return }
        tab.initialPinnedURL = tab.url
        allTabs[id] = tab
    }
    
    public func closeActiveTab() {
        if let activeId = currentWorkspace.activeTabId {
            closeTab(activeId)
        }
    }
    
    public func togglePinActiveTab() {
        if let activeId = currentWorkspace.activeTabId {
            togglePinTab(activeId)
        }
    }
    
    public func reopenLastClosedTab() {
        guard let last = closedTabsHistory.popLast() else { return }
        var restored = last
        restored.workspaceId = activeWorkspaceId
        allTabs[restored.id] = restored
        if let wsIdx = workspaces.firstIndex(where: { $0.id == activeWorkspaceId }) {
            workspaces[wsIdx].tabIds.append(restored.id)
            workspaces[wsIdx].activeTabId = restored.id
        }
        _ = getOrCreateWebView(for: restored.id)
        self.omnibarText = restored.url.absoluteString
    }
    
    public func closeAllUnpinnedTabs() {
        let toClose = unpinnedTabs.map { $0.id }
        for id in toClose {
            closeTab(id)
        }
    }
    
    public func focusOmnibar() {
        if sidebarMode == .hidden {
            withAnimation(ZenTokens.springAnimation) {
                sidebarMode = .expanded
            }
        }
        self.isOmnibarFocused = true
    }
    
    public func togglePinTab(_ id: UUID) {
        guard var tab = allTabs[id] else { return }
        tab.isPinned.toggle()
        if !tab.isPinned {
            tab.isEssential = false
        } else if tab.initialPinnedURL == nil {
            tab.initialPinnedURL = tab.url
        }
        allTabs[id] = tab
    }
    
    public func toggleEssentialTab(_ id: UUID) {
        guard var tab = allTabs[id] else { return }
        if tab.isEssential {
            tab.isEssential = false
            tab.isPinned = false
        } else if essentialTabs.count < 12 {
            tab.isEssential = true
            tab.isPinned = true
            if tab.initialPinnedURL == nil {
                tab.initialPinnedURL = tab.url
            }
        }
        allTabs[id] = tab
    }
    
    public func createTabBelow(_ id: UUID) {
        triggerHaptic()
        let newTab = ZenTab(url: URL(string: "about:blank")!, title: "Nuova scheda", isPinned: false, workspaceId: activeWorkspaceId)
        allTabs[newTab.id] = newTab
        if let wsIdx = workspaces.firstIndex(where: { $0.id == activeWorkspaceId }) {
            if let pos = workspaces[wsIdx].tabIds.firstIndex(of: id) {
                workspaces[wsIdx].tabIds.insert(newTab.id, at: pos + 1)
            } else {
                workspaces[wsIdx].tabIds.append(newTab.id)
            }
            workspaces[wsIdx].activeTabId = newTab.id
        }
        omnibarText = ""
        isOmnibarFocused = true
    }
    
    public func duplicateTab(_ id: UUID) {
        guard let source = allTabs[id] else { return }
        let copy = ZenTab(url: source.url, title: source.title, isPinned: false, workspaceId: activeWorkspaceId, folderName: source.folderName)
        allTabs[copy.id] = copy
        if let wsIdx = workspaces.firstIndex(where: { $0.id == activeWorkspaceId }) {
            if let pos = workspaces[wsIdx].tabIds.firstIndex(of: id) {
                workspaces[wsIdx].tabIds.insert(copy.id, at: pos + 1)
            } else {
                workspaces[wsIdx].tabIds.append(copy.id)
            }
            workspaces[wsIdx].activeTabId = copy.id
        }
        if copy.url.absoluteString != "about:blank" {
            _ = getOrCreateWebView(for: copy.id)
        }
    }
    
    public func reloadTab(_ id: UUID) {
        webViewPool[id]?.reload()
    }
    
    public func unloadTab(_ id: UUID) {
        guard var tab = allTabs[id] else { return }
        if tab.isPinned || tab.isEssential {
            unloadPinnedTab(id)
            return
        }
        webViewObservers[id]?.forEach { $0.invalidate() }
        webViewObservers.removeValue(forKey: id)
        webViewPool.removeValue(forKey: id)
        tab.isUnloaded = true
        tab.isLoading = false
        tab.progress = 0.0
        allTabs[id] = tab
    }
    
    public func moveTab(_ id: UUID, toWorkspace targetWsId: UUID) {
        guard var tab = allTabs[id],
              let fromIdx = workspaces.firstIndex(where: { $0.tabIds.contains(id) }),
              let toIdx = workspaces.firstIndex(where: { $0.id == targetWsId }),
              fromIdx != toIdx else { return }
        workspaces[fromIdx].tabIds.removeAll { $0 == id }
        if workspaces[fromIdx].activeTabId == id {
            workspaces[fromIdx].activeTabId = workspaces[fromIdx].tabIds.last
        }
        tab.workspaceId = targetWsId
        tab.isEssential = false
        allTabs[id] = tab
        workspaces[toIdx].tabIds.append(id)
        switchWorkspace(to: targetWsId)
        selectTab(id)
    }
    
    public func createFolder(_ name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        var list = workspaceFolders[activeWorkspaceId] ?? []
        if !list.contains(clean) {
            list.append(clean)
            workspaceFolders[activeWorkspaceId] = list
        }
        folderExpansionState[clean] = true
    }
    
    public func moveTab(_ id: UUID, toFolder folderName: String?) {
        guard var tab = allTabs[id] else { return }
        tab.folderName = folderName
        tab.isEssential = false
        if let folderName {
            tab.isPinned = true
            createFolder(folderName)
        }
        allTabs[id] = tab
    }
    
    public func renameFolder(_ oldName: String, to newName: String) {
        let clean = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, oldName != clean else { return }
        for (id, var tab) in allTabs where tab.folderName == oldName {
            tab.folderName = clean
            allTabs[id] = tab
        }
        if var list = workspaceFolders[activeWorkspaceId], let idx = list.firstIndex(of: oldName) {
            list[idx] = clean
            workspaceFolders[activeWorkspaceId] = list
        }
        folderExpansionState[clean] = folderExpansionState[oldName] ?? true
        folderExpansionState.removeValue(forKey: oldName)
    }
    
    public func unloadFolderTabs(_ folderName: String) {
        for tab in tabs(inFolder: folderName) {
            unloadTab(tab.id)
        }
    }
    
    public func moveFolder(_ folderName: String, toWorkspace targetWsId: UUID) {
        for tab in tabs(inFolder: folderName) {
            moveTab(tab.id, toWorkspace: targetWsId)
        }
    }
    
    public func ungroupFolder(_ folderName: String) {
        for (id, var tab) in allTabs where tab.folderName == folderName {
            tab.folderName = nil
            tab.isPinned = false
            allTabs[id] = tab
        }
        workspaceFolders[activeWorkspaceId]?.removeAll(where: { $0 == folderName })
        folderExpansionState.removeValue(forKey: folderName)
    }
    
    public func deleteFolder(_ folderName: String) {
        for tab in tabs(inFolder: folderName) {
            var t = tab
            t.isPinned = false
            t.isEssential = false
            allTabs[tab.id] = t
            closeTab(tab.id)
        }
        workspaceFolders[activeWorkspaceId]?.removeAll(where: { $0 == folderName })
        folderExpansionState.removeValue(forKey: folderName)
    }
    
    public func closeOtherUnpinnedTabs(except keepId: UUID) {
        let toClose = unpinnedTabs.map { $0.id }.filter { $0 != keepId }
        for id in toClose {
            closeTab(id)
        }
    }
    
    public func addRouteForTab(_ id: UUID) {
        guard let host = allTabs[id]?.url.host, !host.isEmpty else { return }
        addRouteRule(pattern: host, workspaceId: activeWorkspaceId)
    }
    
    // MARK: - Split View Actions
    public func splitVertical(secondaryId: UUID? = nil) {
        let targetId = secondaryId ?? unpinnedTabs.first(where: { $0.id != currentWorkspace.activeTabId })?.id ?? pinnedTabs.first(where: { $0.id != currentWorkspace.activeTabId })?.id
        guard let secId = targetId else { return }
        
        withAnimation(ZenTokens.springAnimation) {
            self.splitOrientation = .vertical
            self.secondaryTabId = secId
            self.isSplitViewActive = true
        }
        _ = getOrCreateWebView(for: secId)
    }
    
    public func splitHorizontal(secondaryId: UUID? = nil) {
        let targetId = secondaryId ?? unpinnedTabs.first(where: { $0.id != currentWorkspace.activeTabId })?.id ?? pinnedTabs.first(where: { $0.id != currentWorkspace.activeTabId })?.id
        guard let secId = targetId else { return }
        
        withAnimation(ZenTokens.springAnimation) {
            self.splitOrientation = .horizontal
            self.secondaryTabId = secId
            self.isSplitViewActive = true
        }
        _ = getOrCreateWebView(for: secId)
    }
    
    public func unsplit() {
        withAnimation(ZenTokens.springAnimation) {
            self.isSplitViewActive = false
            self.secondaryTabId = nil
        }
    }
    
    public func setHardwareKeyboardActive(_ active: Bool) {
        guard isHardwareKeyboardActive != active else { return }
        withAnimation(ZenTokens.springAnimation) {
            if active {
                // Keep sidebar closed if it was closed in Touch mode
                if !isTouchDrawerOpen {
                    sidebarMode = .hidden
                } else {
                    sidebarMode = (toolbarLayout == .collapsed) ? .compact : .expanded
                }
            } else {
                // Sync touch drawer state from current sidebarMode
                isTouchDrawerOpen = (sidebarMode != .hidden)
            }
            isHardwareKeyboardActive = active
            for wv in webViewPool.values {
                wv.allowsLinkPreview = active
                wv.evaluateJavaScript("window.__zenTouchGlanceEnabled = \(active ? "false" : "true");", completionHandler: nil)
            }
        }
    }
    
    public func toggleSidebar() {
        triggerHaptic()
        withAnimation(ZenTokens.springAnimation) {
            if !isHardwareKeyboardActive {
                isTouchDrawerOpen.toggle()
            } else if sidebarMode == .hidden {
                sidebarMode = (toolbarLayout == .collapsed) ? .compact : .expanded
            } else {
                sidebarMode = .hidden
            }
        }
    }
    
    public func reapplyExtensionsToAllWebViews(reloadActive: Bool = false) {
        Task {
            await ZenAdBlockEngine.shared.compileRules()
            for (tabId, wv) in webViewPool {
                ZenAdBlockEngine.shared.apply(to: wv, pageURL: allTabs[tabId]?.url)
            }
            if reloadActive, let activeId = currentWorkspace.activeTabId, let wv = webViewPool[activeId] {
                wv.reload()
            }
        }
    }
    
    // MARK: - Zen Glance ("Sguardo")
    public func openGlance(url: URL) {
        triggerHaptic()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
            self.glanceURL = url
        }
    }
    
    public func closeGlance() {
        withAnimation(.easeOut(duration: 0.18)) {
            self.glanceURL = nil
        }
    }
    
    public func promoteGlanceToTab(url: URL) {
        closeGlance()
        createTab(url: url, switchToNew: true)
    }
    
    public func promoteGlanceToSplit(url: URL) {
        closeGlance()
        if currentWorkspace.activeTabId == nil {
            createTab(url: url, switchToNew: true)
            return
        }
        let newTab = ZenTab(url: url, title: url.host ?? "Split", isPinned: false, workspaceId: activeWorkspaceId)
        allTabs[newTab.id] = newTab
        if let idx = workspaces.firstIndex(where: { $0.id == activeWorkspaceId }) {
            workspaces[idx].tabIds.append(newTab.id)
        }
        splitVertical(secondaryId: newTab.id)
    }
    
    // MARK: - Zoom, Copy URL, Screenshot, Share & Find in Page
    public func showToast(_ message: String) {
        triggerHaptic()
        withAnimation(ZenTokens.quickAnimation) {
            toastMessage = message
            showCopiedURLToast = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            withAnimation(ZenTokens.quickAnimation) {
                if self?.toastMessage == message {
                    self?.toastMessage = nil
                    self?.showCopiedURLToast = false
                }
            }
        }
    }
    
    public func copyActiveURL() {
        guard let tab = activeTab, tab.url.absoluteString != "about:blank" else { return }
        #if canImport(UIKit)
        UIPasteboard.general.string = tab.url.absoluteString
        #endif
        showToast("Copied current URL")
    }
    
    public func takeActiveWebViewScreenshot() {
        guard let activeId = currentWorkspace.activeTabId, let wv = webViewPool[activeId] else {
            showToast("Nessuna pagina aperta")
            return
        }
        let host = activeTab?.url.host ?? "pagina"
        wv.takeSnapshot(with: nil) { [weak self] image, _ in
            DispatchQueue.main.async {
                guard let self, let image, let pngData = image.pngData() else { return }
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyyMMdd-HHmmss"
                let filename = "ZenPad-\(host)-\(formatter.string(from: Date())).png"
                if let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                    let fileURL = docs.appendingPathComponent(filename)
                    try? pngData.write(to: fileURL)
                    let sizeText = ByteCountFormatter.string(fromByteCount: Int64(pngData.count), countStyle: .file)
                    self.downloads.insert(
                        ZenDownloadItem(filename: filename, sizeText: sizeText, sourceHost: host, dateText: "Oggi", url: fileURL),
                        at: 0
                    )
                }
                self.showToast("Screenshot salvato")
            }
        }
    }
    
    public func shareActiveURL() {
        guard let tab = activeTab, tab.url.absoluteString != "about:blank" else { return }
        shareURL(tab.url)
    }
    
    public func shareURL(_ url: URL) {
        #if canImport(UIKit)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootVC = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = rootVC.view
            popover.sourceRect = CGRect(x: rootVC.view.bounds.midX, y: 80, width: 1, height: 1)
        }
        rootVC.present(activity, animated: true)
        #endif
    }
    
    public var pageZoomPercentage: Int {
        Int((pageZoom * 100).rounded())
    }
    
    public func zoomIn() {
        setPageZoom(min(2.0, pageZoom + 0.1))
    }
    
    public func zoomOut() {
        setPageZoom(max(0.5, pageZoom - 0.1))
    }
    
    public func resetZoom() {
        setPageZoom(1.0)
    }
    
    private func setPageZoom(_ value: Double) {
        triggerHaptic()
        pageZoom = value
        if let activeId = currentWorkspace.activeTabId, let wv = webViewPool[activeId] {
            wv.pageZoom = CGFloat(value)
        }
    }
    
    public func findInPage(_ query: String, forward: Bool = true) {
        self.findQuery = query
        guard !query.isEmpty, let activeId = currentWorkspace.activeTabId, let wv = webViewPool[activeId] else { return }
        let config = WKFindConfiguration()
        config.backwards = !forward
        config.caseSensitive = false
        wv.find(query, configuration: config) { _ in }
    }
    
    public func clearFindInPage() {
        self.findQuery = ""
        self.isFindBarOpen = false
        if let activeId = currentWorkspace.activeTabId, let wv = webViewPool[activeId] {
            wv.evaluateJavaScript("window.getSelection()?.removeAllRanges();", completionHandler: nil)
        }
    }
    
    // MARK: - Workspace & Tab State Persistence
    private static let savedStateKey = "zen.savedState.v1"
    private var pendingSaveWorkItem: DispatchWorkItem?
    
    private func scheduleSaveState() {
        guard !isRestoringState else { return }
        pendingSaveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveWorkspaceState()
        }
        pendingSaveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: item)
    }
    
    public func saveWorkspaceState() {
        guard !workspaces.isEmpty else { return }
        updateHomeScreenShortcuts()
        let snapshot = ZenPersistedState(
            workspaces: workspaces,
            activeWorkspaceId: activeWorkspaceId,
            allTabs: allTabs,
            folderExpansionState: folderExpansionState,
            workspaceFolders: workspaceFolders,
            routeRules: routeRules,
            defaultExternalRoute: defaultExternalRoute,
            boosts: boosts,
            browsingHistory: Array(browsingHistory.prefix(200)),
            downloads: Array(downloads.prefix(100)),
            mediaItems: Array(mediaItems.prefix(100))
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: Self.savedStateKey)
        }
    }
    
    @discardableResult
    public func loadWorkspaceState(from customDefaults: UserDefaults = .standard) -> Bool {
        guard let data = customDefaults.data(forKey: Self.savedStateKey),
              let decoded = try? JSONDecoder().decode(ZenPersistedState.self, from: data),
              !decoded.workspaces.isEmpty else {
            return false
        }
        isRestoringState = true
        self.allTabs = decoded.allTabs.mapValues { tab in
            var copy = tab
            copy.isLoading = false
            copy.progress = 0.0
            copy.canGoBack = false
            copy.canGoForward = false
            if copy.isPinned || copy.isEssential {
                copy.isUnloaded = true
            }
            return copy
        }
        self.workspaces = decoded.workspaces.map { ws in
            var copy = ws
            // Non mostrare una vecchia scheda about:blank o scaricata all'avvio
            if let activeId = copy.activeTabId,
               let activeTab = self.allTabs[activeId],
               activeTab.url.absoluteString == "about:blank" || activeTab.isUnloaded {
                copy.activeTabId = nil
            }
            return copy
        }
        if decoded.workspaces.contains(where: { $0.id == decoded.activeWorkspaceId }) {
            self.activeWorkspaceId = decoded.activeWorkspaceId
        } else {
            self.activeWorkspaceId = decoded.workspaces[0].id
        }
        self.folderExpansionState = decoded.folderExpansionState
        self.workspaceFolders = decoded.workspaceFolders ?? [:]
        self.routeRules = decoded.routeRules
        self.defaultExternalRoute = decoded.defaultExternalRoute
        self.boosts = decoded.boosts
        var seenHistoryURLs = Set<String>()
        self.browsingHistory = decoded.browsingHistory.filter { entry in
            seenHistoryURLs.insert(entry.url.absoluteString).inserted
        }
        self.downloads = decoded.downloads
        self.mediaItems = decoded.mediaItems
        isRestoringState = false
        return true
    }
    
    // MARK: - Home Screen Dynamic Quick Actions (Open Tabs)
    public func updateHomeScreenShortcuts() {
        #if canImport(UIKit)
        let openTabs = (pinnedTabs.filter { !$0.isUnloaded } + unpinnedTabs)
            .sorted { $0.lastAccessed > $1.lastAccessed }
            .prefix(2)
        
        var items: [UIApplicationShortcutItem] = []
        for tab in openTabs {
            let title = tab.title.isEmpty ? (tab.url.host ?? "Scheda aperta") : tab.title
            items.append(
                UIApplicationShortcutItem(
                    type: "com.lollo.ZenPad.openTab",
                    localizedTitle: title,
                    localizedSubtitle: tab.url.host,
                    icon: UIApplicationShortcutIcon(systemImageName: "globe"),
                    userInfo: ["tabId": tab.id.uuidString as NSSecureCoding]
                )
            )
        }
        UIApplication.shared.shortcutItems = items
        #endif
    }
    
    // MARK: - Color Persistence Helpers
    private func saveCustomColor(_ color: Color) {
        #if canImport(UIKit)
        let uiColor = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) {
            defaults.set([Double(r), Double(g), Double(b), Double(a)], forKey: "zen.customAccentRGBA")
        }
        #endif
    }
    
    private static func loadCustomColor(from d: UserDefaults) -> Color? {
        guard let arr = d.array(forKey: "zen.customAccentRGBA") as? [Double], arr.count == 4 else { return nil }
        return Color(red: arr[0], green: arr[1], blue: arr[2], opacity: arr[3])
    }
}
