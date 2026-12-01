import SwiftUI

public struct ContentView: View {
    @ObservedObject private var state = ZenStateManager.shared
    @State private var centeredSearchText: String = ""
    @State private var showTopBarSiteControls: Bool = false
    @State private var showOpenTabsPopover: Bool = false
    @FocusState private var isCenteredSearchFocused: Bool
    @Environment(\.colorScheme) private var systemColorScheme
    
    public init() {}
    
    public var body: some View {
        ZStack(alignment: .topLeading) {
            // Background Canvas (Adaptive Light/Dark + Optional Zen Grain)
            ZStack {
                ZenTokens.backgroundDark
                    .ignoresSafeArea()
                
                if state.showBackgroundGrain, let grainImage = loadGrainImage() {
                    Image(uiImage: grainImage)
                        .resizable(resizingMode: .tile)
                        .opacity(systemColorScheme == .dark ? 0.10 : 0.04)
                        .blendMode(systemColorScheme == .dark ? .screen : .multiply)
                        .ignoresSafeArea()
                }
            }
            .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Full-width Top Toolbar in modalità Touch oppure quando l'utente sceglie "Barra multipla"
                if state.toolbarLayout == .multiple || !state.isHardwareKeyboardActive {
                    multipleModeTopBar
                        .padding(.horizontal, 12)
                        .padding(.top, 6)
                        .padding(.bottom, 4)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                HStack(spacing: 0) {
                    if !state.tabsOnRight {
                        sidebarOrEdgeTrigger
                    }
                    
                    // MARK: - Main Content Area
                    ZStack {
                        if isNewTabActive {
                            centeredNewTabPage
                        } else {
                            let pad: CGFloat = state.floatingCardPadding ? 8 : 0
                            ZenSplitContainerView(state: state)
                                .padding(.top, state.floatingCardPadding ? 4 : 0)
                                .padding(.horizontal, pad)
                                .padding(.bottom, state.floatingCardPadding ? 8 : 0)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        
                        // Touch-friendly Find in Page bar
                        if state.isFindBarOpen {
                            VStack {
                                findInPageBar
                                    .padding(.top, 10)
                                    .padding(.trailing, 16)
                                Spacer()
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .transition(.move(edge: .top).combined(with: .opacity))
                        }
                        
                        // Zen Toast Notification ("Copied current URL" / "Screenshot salvato")
                        if let toast = state.toastMessage ?? (state.showCopiedURLToast ? "Copied current URL" : nil) {
                            VStack {
                                Text(toast)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 12)
                                    .background(
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(Color(red: 28/255, green: 28/255, blue: 32/255).opacity(0.96))
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(state.activeAccentColor.opacity(0.18))
                                        }
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(state.activeAccentColor.opacity(0.75), lineWidth: 1.5)
                                    )
                                    .shadow(color: .black.opacity(0.50), radius: 16, y: 6)
                                    .padding(.top, 16)
                                    .padding(.trailing, 18)
                                Spacer()
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.88, anchor: .topTrailing)).combined(with: .offset(y: -8)),
                                removal: .opacity.combined(with: .scale(scale: 0.94, anchor: .topTrailing))
                            ))
                        }
                        
                        // Left/Right edge swipe strip for touch-only users when sidebar is hidden
                        if state.effectiveSidebarWidth == 0 {
                            HStack {
                                if state.tabsOnRight { Spacer() }
                                Color.clear
                                    .frame(width: 22)
                                    .contentShape(Rectangle())
                                    .gesture(
                                        DragGesture(minimumDistance: 16)
                                            .onEnded { value in
                                                let dx = value.translation.width
                                                if (!state.tabsOnRight && dx > 24) || (state.tabsOnRight && dx < -24) {
                                                    state.toggleSidebar()
                                                }
                                            }
                                    )
                                if !state.tabsOnRight { Spacer() }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    
                    if state.tabsOnRight {
                        sidebarOrEdgeTrigger
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            
            // Edge hover trigger (0px layout impact so left & right gaps stay 100% symmetrical)
            if state.sidebarMode == .hidden && !state.isSidebarHovered && !state.isStuffPanelOpen {
                HStack {
                    if state.tabsOnRight { Spacer() }
                    Color.black.opacity(0.001)
                        .frame(width: 14)
                        .contentShape(Rectangle())
                        .onHover { hovering in
                            if hovering {
                                withAnimation(ZenTokens.springAnimation) {
                                    state.isSidebarHovered = true
                                }
                            }
                        }
                    if !state.tabsOnRight { Spacer() }
                }
            }
            
            // Floating Sidebar Overlay on mouse hover when sidebar is hidden (Image 1!)
            if state.sidebarMode == .hidden && state.isSidebarHovered && !state.isStuffPanelOpen {
                HStack {
                    if state.tabsOnRight { Spacer() }
                    ZenSidebarView(state: state)
                        .frame(width: state.sidebarWidth)
                        .background(ZenTokens.sidebarDark.opacity(0.98))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(ZenTokens.borderColor, lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.45), radius: 20, x: state.tabsOnRight ? -4 : 4, y: 4)
                        .padding(10)
                        .contentShape(Rectangle())
                        .onHover { hovering in
                            if !hovering {
                                withAnimation(ZenTokens.springAnimation) {
                                    state.isSidebarHovered = false
                                }
                            }
                        }
                    if !state.tabsOnRight { Spacer() }
                }
                .transition(.move(edge: state.tabsOnRight ? .trailing : .leading).combined(with: .opacity))
            }
            
            // Floating Zen Search / Command Overlay (Cmd+L o click su Cerca)
            if state.isOmnibarFocused {
                ZenFloatingSearchOverlay(state: state, isPresented: $state.isOmnibarFocused)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
            
            // Zen Glance ("Sguardo") Floating Modal (Long-press touch or Option+Click)
            if let glanceURL = state.glanceURL {
                ZenGlanceOverlay(state: state, url: glanceURL)
                    .zIndex(50)
                    .transition(.opacity.combined(with: .scale(scale: 0.93)))
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .preferredColorScheme(state.appearanceMode.colorScheme)
        .tint(state.tintOverride)
        .sheet(isPresented: $state.isSettingsOpen) {
            ZenSettingsView(state: state)
                .preferredColorScheme(state.appearanceMode.colorScheme)
                .tint(state.tintOverride)
        }
        .zenCommands(state: state)
    }
    
    @ViewBuilder
    private var sidebarOrEdgeTrigger: some View {
        if state.isStuffPanelOpen {
            ZenStuffPanelView(state: state)
                .transition(.move(edge: state.tabsOnRight ? .trailing : .leading))
        } else if state.effectiveSidebarWidth > 0 {
            ZenSidebarView(state: state)
                .transition(.move(edge: state.tabsOnRight ? .trailing : .leading))
        }
    }
    
    // MARK: - Top Bar for Touch & "Barra multipla" Layout (stile Zen Desktop)
    private var multipleModeTopBar: some View {
        let accent = state.activeAccentColor
        let canBack = state.activeTab?.canGoBack ?? false
        let canFwd = state.activeTab?.canGoForward ?? false
        let isLoading = state.activeTab?.isLoading ?? false
        let activeRealTab: ZenTab? = {
            if let tab = state.activeTab, tab.url.absoluteString != "about:blank", !tab.isUnloaded {
                return tab
            }
            return nil
        }()
        
        return HStack(spacing: 6) {
            Button(action: { state.toggleSidebar() }) {
                Image(systemName: state.tabsOnRight ? "sidebar.right" : "sidebar.left")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(accent)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            
            Button(action: { state.goBack() }) {
                Image(systemName: "arrow.left")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(accent.opacity(canBack ? 1.0 : 0.35))
                    .frame(width: 30, height: 32)
                    .contentShape(Rectangle())
            }
            .disabled(!canBack)
            .buttonStyle(.plain)
            
            Button(action: { state.goForward() }) {
                Image(systemName: "arrow.right")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(accent.opacity(canFwd ? 1.0 : 0.35))
                    .frame(width: 30, height: 32)
                    .contentShape(Rectangle())
            }
            .disabled(!canFwd)
            .buttonStyle(.plain)
            
            Button(action: { state.reload() }) {
                Image(systemName: isLoading ? "xmark" : "arrow.clockwise")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(accent)
                    .frame(width: 30, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            
            Button(action: { state.goHome() }) {
                Image(systemName: "house")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(accent)
                    .frame(width: 30, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            
            // Centered Zen URL / Search Pill
            HStack(spacing: 6) {
                Button(action: {
                    withAnimation(ZenTokens.quickAnimation) {
                        state.isOmnibarFocused = true
                    }
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: activeRealTab != nil ? "lock.fill" : "magnifyingglass")
                            .font(.system(size: 11.5))
                            .foregroundColor(activeRealTab != nil ? accent : ZenTokens.secondaryText)
                        
                        let displayText: String = {
                            if let tab = activeRealTab {
                                let host = tab.url.host ?? tab.title
                                return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
                            }
                            return "Cerca o inserisci un indirizzo..."
                        }()
                        
                        Text(displayText)
                            .font(.system(size: 13))
                            .foregroundColor(activeRealTab == nil ? ZenTokens.secondaryText.opacity(0.7) : ZenTokens.primaryText)
                            .lineLimit(1)
                        
                        Spacer(minLength: 4)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                
                if activeRealTab != nil {
                    Button(action: { state.copyActiveURL() }) {
                        Image(systemName: "link")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(ZenTokens.secondaryText)
                            .frame(width: 26, height: 26)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                
                // Zen Site Controls & Extensions Button (Image 2)
                Button(action: { showTopBarSiteControls.toggle() }) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(showTopBarSiteControls ? accent : ZenTokens.secondaryText)
                        .frame(width: 26, height: 22)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(showTopBarSiteControls ? accent.opacity(0.8) : ZenTokens.secondaryText.opacity(0.45), lineWidth: 1.2)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showTopBarSiteControls, arrowEdge: .top) {
                    ZenSiteControlsPopover(state: state) {
                        showTopBarSiteControls = false
                    }
                }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .background(ZenTokens.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(ZenTokens.subtleBorder, lineWidth: 1)
            )
            
            // Open Tabs Switcher Button
            let openCount = state.unpinnedTabs.count + state.pinnedTabs.filter { !$0.isUnloaded }.count
            Button(action: { showOpenTabsPopover.toggle() }) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(accent, lineWidth: 1.4)
                        .frame(width: 20, height: 20)
                    Text("\(openCount)")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundColor(accent)
                }
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showOpenTabsPopover, arrowEdge: .top) {
                openTabsPopover(accent: accent)
            }
            
            Button(action: { state.isSettingsOpen = true }) {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(accent)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Touch-Friendly Find in Page Bar
    private var findInPageBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundColor(ZenTokens.secondaryText)
            TextField("Trova nella pagina...", text: $state.findQuery)
                .font(.system(size: 13))
                .foregroundColor(ZenTokens.primaryText)
                .frame(width: 180)
                .onSubmit { state.findInPage(state.findQuery, forward: true) }
                .onChange(of: state.findQuery) { _, val in
                    state.findInPage(val, forward: true)
                }
            Button(action: { state.findInPage(state.findQuery, forward: false) }) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(action: { state.findInPage(state.findQuery, forward: true) }) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(action: { state.clearFindInPage() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(ZenTokens.sidebarDark)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(ZenTokens.borderColor, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
    }
    
    private func openTabsPopover(accent: Color) -> some View {
        let loadedPinned = state.pinnedTabs.filter { !$0.isUnloaded }
        let tabs = loadedPinned + state.unpinnedTabs
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Schede aperte (\(tabs.count))")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(ZenTokens.primaryText)
                Spacer()
                Button(action: {
                    showOpenTabsPopover = false
                    state.createTab()
                }) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(accent)
                        .frame(width: 26, height: 26)
                        .background(ZenTokens.elevatedSurface)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
            
            Divider().background(ZenTokens.borderColor)
            
            if tabs.isEmpty {
                Text("Nessuna scheda aperta")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .padding(.vertical, 8)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(tabs) { tab in
                            let isActive = state.currentWorkspace.activeTabId == tab.id
                            HStack(spacing: 8) {
                                Button(action: {
                                    state.selectTab(tab.id)
                                    showOpenTabsPopover = false
                                }) {
                                    HStack(spacing: 8) {
                                        ZenFaviconView(url: tab.url, size: 16)
                                        Text(tab.title.isEmpty ? (tab.url.host ?? "Scheda") : tab.title)
                                            .font(.system(size: 12.5, weight: isActive ? .semibold : .regular))
                                            .foregroundColor(isActive ? accent : ZenTokens.primaryText)
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                    .frame(minHeight: 34)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                
                                Button(action: { state.closeTab(tab.id) }) {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(ZenTokens.secondaryText)
                                        .frame(width: 26, height: 26)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .background(isActive ? ZenTokens.activeTabBackground : ZenTokens.elevatedSurface.opacity(0.5))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                    }
                }
                .frame(maxHeight: 260)
            }
        }
        .padding(12)
        .frame(width: 270)
        .background(ZenTokens.sidebarDark)
    }
    
    // Check if the current view should show the Centered Search (Zen New Tab)
    private var isNewTabActive: Bool {
        guard let tab = state.activeTab else { return true }
        let urlStr = tab.url.absoluteString
        return urlStr.isEmpty || urlStr == "about:blank" || urlStr == "about:zen" || (tab.title == "Nuova scheda" && urlStr.contains("duckduckgo.com") && !tab.isLoading && tab.progress == 0.0)
    }
    
    // MARK: - Zen Clean New Tab Canvas
    private var centeredNewTabPage: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private static let cachedGrainImage: UIImage? = {
        if let bundlePath = Bundle.module.path(forResource: "grain-bg", ofType: "png") {
            return UIImage(contentsOfFile: bundlePath)
        }
        return nil
    }()
    
    private func loadGrainImage() -> UIImage? {
        Self.cachedGrainImage
    }
}
