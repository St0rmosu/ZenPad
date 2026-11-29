import SwiftUI

public struct ZenSidebarView: View {
    @ObservedObject var state: ZenStateManager
    @FocusState private var isOmnibarFocused: Bool
    @State private var folderToRename: String? = nil
    @State private var renameFolderText: String = ""
    @State private var tabForNewFolder: UUID? = nil
    @State private var newFolderText: String = ""
    @State private var isCreatingSidebarFolder: Bool = false
    @State private var showSidebarSiteControls: Bool = false
    @State private var dragStartWidth: CGFloat? = nil
    @State private var isResizingSidebar: Bool = false
    @ObservedObject private var faviconCache = ZenFaviconCache.shared
    
    public init(state: ZenStateManager) {
        self.state = state
    }
    
    public var body: some View {
        let isFloatingOverlay = state.sidebarMode == .hidden && state.isSidebarHovered
        let isExpanded = isFloatingOverlay || state.effectiveSidebarWidth > ZenTokens.sidebarCompactWidth
        let accent = state.activeAccentColor
        let topBarVisible = !isFloatingOverlay && (state.toolbarLayout == .multiple || !state.isHardwareKeyboardActive)
        
        VStack(spacing: 0) {
            // MARK: - Row 1: Top Navigation Controls (nascosti se è già attiva la barra superiore a tutta larghezza)
            if !topBarVisible {
                topBarSection(isExpanded: isExpanded, accent: accent)
                    .padding(.horizontal, isExpanded ? 8 : 6)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
            } else {
                Spacer().frame(height: 6)
            }
            
            if isExpanded {
                // MARK: - Row 2: Omnibar inside Sidebar (nascosta quando è già attiva la barra superiore)
                if !topBarVisible {
                    sidebarOmnibar(accent: accent)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 8)
                }
                
                // MARK: - Row 3: Pinned Tabs 3-Column Grid
                pinnedTabsGrid(accent: accent)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                
                // MARK: - Row 4: Workspace Indicator Header
                workspaceHeader(accent: accent)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 6)
                
                // MARK: - Optional Top New Tab Button (when showNewTabButtonAtTop is enabled)
                if state.showNewTabButtonInSidebar && state.showNewTabButtonAtTop {
                    Button(action: { state.createTab() }) {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(accent)
                            Text("Nuova scheda")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(ZenTokens.primaryText)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(ZenTokens.hoverBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 6)
                }
                
                // MARK: - Scrollable Tabs Area (Folders & Unpinned tabs) + Empty Sidebar Context Menu
                ZStack(alignment: .top) {
                    Color.clear
                        .contentShape(Rectangle())
                        .contextMenu {
                            sidebarEmptyContextMenu
                        }
                    
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 2) {
                            // MARK: - Row 5: Collapsible Folders
                            if state.showTabFolders {
                                ForEach(state.folderNames, id: \.self) { folderName in
                                    folderView(name: folderName, accent: accent)
                                }
                            }
                            
                            // MARK: - Row 6: Pinned (Non-Essential) Tabs
                            if !state.pinnedListTabs.isEmpty {
                                ForEach(state.pinnedListTabs) { tab in
                                    tabRow(tab: tab, accent: accent, isPinnedRow: true)
                                }
                            }
                            
                            // MARK: - Row 7: Unpinned Normal Tabs (+ Pulisci come su Zen)
                            if !state.unpinnedTabs.isEmpty {
                                HStack {
                                    Rectangle()
                                        .fill(ZenTokens.borderColor)
                                        .frame(height: 1)
                                    Button(action: { state.closeAllUnpinnedTabs() }) {
                                        Text("Pulisci")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundColor(ZenTokens.secondaryText)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 4)
                                .padding(.vertical, 3)
                            }
                            
                            unpinnedTabsList(accent: accent)
                            
                            // Spazio vuoto cliccabile con tasto destro anche dentro lo ScrollView
                            Color.clear
                                .frame(maxWidth: .infinity, minHeight: 260)
                                .contentShape(Rectangle())
                                .contextMenu {
                                    sidebarEmptyContextMenu
                                }
                        }
                        .padding(.horizontal, 6)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // Compact Sidebar (Icons only)
                compactTabsView(accent: accent)
                Spacer(minLength: 0)
            }
            
            // MARK: - Row 8: Bottom Dock Footer
            bottomDock(isExpanded: isExpanded, accent: accent)
        }
        .frame(width: isFloatingOverlay ? state.sidebarWidth : state.effectiveSidebarWidth)
        .background(
            Group {
                if state.accentSource == .ipadSystem {
                    Rectangle().fill(.ultraThinMaterial)
                } else {
                    Color.clear
                }
            }
        )
        .overlay(
            ZStack {
                Rectangle()
                    .fill(isResizingSidebar ? accent.opacity(0.65) : Color.clear)
                    .frame(width: isResizingSidebar ? 2.5 : 1)
                
                if isExpanded {
                    Color.clear
                        .frame(width: 10)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 1)
                                .onChanged { value in
                                    if dragStartWidth == nil {
                                        dragStartWidth = state.sidebarWidth
                                        isResizingSidebar = true
                                    }
                                    let base = dragStartWidth ?? state.sidebarWidth
                                    let delta = state.tabsOnRight ? -value.translation.width : value.translation.width
                                    state.sidebarWidth = min(520, max(180, base + delta))
                                }
                                .onEnded { _ in
                                    dragStartWidth = nil
                                    isResizingSidebar = false
                                }
                        )
                }
            },
            alignment: state.tabsOnRight ? .leading : .trailing
        )
        .onChange(of: state.isOmnibarFocused) { _, newValue in
            if isOmnibarFocused != newValue {
                isOmnibarFocused = newValue
            }
        }
        .onChange(of: isOmnibarFocused) { _, newValue in
            if state.isOmnibarFocused != newValue {
                state.isOmnibarFocused = newValue
            }
        }
        .onHover { hovering in
            if state.sidebarMode == .compact || state.sidebarMode == .hidden {
                withAnimation(ZenTokens.springAnimation) {
                    state.isSidebarHovered = hovering
                }
            }
        }
        .alert("Rinomina cartella", isPresented: Binding(
            get: { folderToRename != nil },
            set: { if !$0 { folderToRename = nil } }
        )) {
            TextField("Nome cartella", text: $renameFolderText)
            Button("Annulla", role: .cancel) { folderToRename = nil }
            Button("Salva") {
                if let old = folderToRename {
                    state.renameFolder(old, to: renameFolderText)
                }
                folderToRename = nil
            }
        }
        .alert("Nuova cartella", isPresented: Binding(
            get: { tabForNewFolder != nil },
            set: { if !$0 { tabForNewFolder = nil } }
        )) {
            TextField("Nome cartella", text: $newFolderText)
            Button("Annulla", role: .cancel) { tabForNewFolder = nil }
            Button("Crea") {
                if let tid = tabForNewFolder {
                    let clean = newFolderText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty {
                        state.moveTab(tid, toFolder: clean)
                    }
                }
                tabForNewFolder = nil
            }
        }
        .alert("Nuova cartella", isPresented: $isCreatingSidebarFolder) {
            TextField("Nome cartella", text: $newFolderText)
            Button("Annulla", role: .cancel) { isCreatingSidebarFolder = false }
            Button("Crea") {
                state.createFolder(newFolderText)
                isCreatingSidebarFolder = false
            }
        }
    }
    
    // MARK: - Row 1: Top Navigation Controls (Fluttuanti senza quadrati)
    @ViewBuilder
    private func topBarSection(isExpanded: Bool, accent: Color) -> some View {
        if isExpanded {
            HStack(spacing: 2) {
                Button(action: { state.isMainMenuOpen.toggle() }) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(accent)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .popover(isPresented: $state.isMainMenuOpen, arrowEdge: .bottom) {
                    zenMainMenuPopover(accent: accent)
                }
                
                Button(action: { state.toggleSidebar() }) {
                    Image(systemName: state.tabsOnRight ? "sidebar.right" : "sidebar.left")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(accent)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                
                Spacer(minLength: 2)
                
                let canBack = state.activeTab?.canGoBack ?? false
                let canFwd = state.activeTab?.canGoForward ?? false
                let isLoading = state.activeTab?.isLoading ?? false
                
                Button(action: { state.goBack() }) {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(accent.opacity(canBack ? 1.0 : 0.35))
                        .frame(width: 26, height: 28)
                        .contentShape(Rectangle())
                }
                .disabled(!canBack)
                .buttonStyle(.plain)
                
                Button(action: { state.goForward() }) {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(accent.opacity(canFwd ? 1.0 : 0.35))
                        .frame(width: 26, height: 28)
                        .contentShape(Rectangle())
                }
                .disabled(!canFwd)
                .buttonStyle(.plain)
                
                Button(action: { state.reload() }) {
                    Image(systemName: isLoading ? "xmark" : "arrow.clockwise")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(accent)
                        .frame(width: 24, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                
                Button(action: { state.goHome() }) {
                    Image(systemName: "house")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(accent)
                        .frame(width: 24, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } else {
            VStack(spacing: 6) {
                Button(action: { state.toggleSidebar() }) {
                    Image(systemName: state.tabsOnRight ? "sidebar.right" : "sidebar.left")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(accent)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                
                Button(action: { state.isSettingsOpen = true }) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(accent)
                        .frame(width: 32, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    // MARK: - Row 2: Omnibar inside Sidebar (pulita se vuota, con icone Zen se aperta)
    @State private var copiedLinkFeedback: Bool = false
    
    private func sidebarOmnibar(accent: Color) -> some View {
        let activeRealTab: ZenTab? = {
            if let tab = state.activeTab, tab.url.absoluteString != "about:blank", !tab.isUnloaded {
                return tab
            }
            return nil
        }()
        
        return HStack(spacing: 4) {
            Button(action: {
                withAnimation(ZenTokens.quickAnimation) {
                    state.isOmnibarFocused = true
                }
            }) {
                HStack(spacing: 6) {
                    if activeRealTab == nil {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(ZenTokens.secondaryText)
                            .padding(.leading, 8)
                    }
                    
                    let displayURL: String = {
                        if let tab = activeRealTab {
                            let host = tab.url.host ?? tab.title
                            return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
                        }
                        return "Cerca..."
                    }()
                    
                    Text(displayURL)
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(activeRealTab == nil ? ZenTokens.secondaryText.opacity(0.65) : ZenTokens.primaryText)
                        .lineLimit(1)
                        .padding(.leading, activeRealTab == nil ? 0 : 10)
                    
                    Spacer(minLength: 2)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            
            if activeRealTab != nil {
                HStack(spacing: 3) {
                    Button(action: {
                        state.copyActiveURL()
                        copiedLinkFeedback = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            copiedLinkFeedback = false
                        }
                    }) {
                        Image(systemName: copiedLinkFeedback ? "checkmark" : "link")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(copiedLinkFeedback ? .green : ZenTokens.secondaryText)
                            .frame(width: 22, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    
                    // Zen Site Controls & Extensions Button (Image 2)
                    Button(action: { showSidebarSiteControls.toggle() }) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(showSidebarSiteControls ? accent : ZenTokens.secondaryText)
                            .frame(width: 22, height: 20)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .stroke(showSidebarSiteControls ? accent.opacity(0.8) : ZenTokens.secondaryText.opacity(0.45), lineWidth: 1.1)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showSidebarSiteControls, arrowEdge: state.tabsOnRight ? .trailing : .leading) {
                        ZenSiteControlsPopover(state: state) {
                            showSidebarSiteControls = false
                        }
                    }
                }
                .padding(.trailing, 5)
            } else {
                Button(action: { showSidebarSiteControls.toggle() }) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(showSidebarSiteControls ? accent : ZenTokens.secondaryText)
                        .frame(width: 22, height: 20)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(showSidebarSiteControls ? accent.opacity(0.8) : ZenTokens.secondaryText.opacity(0.45), lineWidth: 1.1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 6)
                .popover(isPresented: $showSidebarSiteControls, arrowEdge: state.tabsOnRight ? .trailing : .leading) {
                    ZenSiteControlsPopover(state: state) {
                        showSidebarSiteControls = false
                    }
                }
            }
        }
        .frame(height: 30)
        .background(ZenTokens.elevatedSurface)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(ZenTokens.subtleBorder, lineWidth: 1)
        )
    }
    
    // MARK: - Row 3: Pinned Tabs Dynamic Grid (1=full, 2=50/50, 3+=auto-wrap rows)
    private func pinnedTabsGrid(accent: Color) -> some View {
        let count = state.pinnedTabs.count
        let colCount: Int = {
            if count <= 1 { return 1 }
            if count == 2 { return 2 }
            let maxPerRow = max(3, Int((state.effectiveSidebarWidth - 16) / 68))
            return min(count, maxPerRow)
        }()
        let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: colCount)
        
        return LazyVGrid(columns: columns, spacing: 5) {
            ForEach(state.pinnedTabs) { tab in
                let isActive = state.currentWorkspace.activeTabId == tab.id
                let tileColor = faviconCache.color(for: tab.url) ?? accent
                ZStack(alignment: .topTrailing) {
                    Button(action: { state.selectTab(tab.id) }) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isActive ? tileColor.opacity(0.30) : ZenTokens.elevatedSurface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(isActive ? tileColor.opacity(0.95) : ZenTokens.subtleBorder, lineWidth: isActive ? 1.5 : 1)
                                )
                            
                            pinnedIcon(for: tab)
                        }
                        .frame(height: 40)
                    }
                    .buttonStyle(.plain)
                    
                    if isActive && !tab.isUnloaded && !state.isHardwareKeyboardActive {
                        Image(systemName: "xmark")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundColor(.white.opacity(0.9))
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(Color.black.opacity(0.55)))
                            .contentShape(Rectangle())
                            .padding(3)
                            .highPriorityGesture(
                                TapGesture().onEnded {
                                    state.unloadPinnedTab(tab.id)
                                }
                            )
                    }
                }
                .contextMenu {
                    // Menu 1: Tasto destro sugli Essential (1:1 con Zen Desktop)
                    Button("Nuova scheda sotto") { state.createTabBelow(tab.id) }
                    Menu("Move to Folder...") {
                        ForEach(state.folderNames, id: \.self) { f in
                            Button(f) { state.moveTab(tab.id, toFolder: f) }
                        }
                        Divider()
                        Button("+ Nuova cartella...") {
                            newFolderText = ""
                            tabForNewFolder = tab.id
                        }
                    }
                    Button("Aggiungi vista divisa...") { state.splitVertical(secondaryId: tab.id) }
                    Divider()
                    Button("Ricarica scheda") { state.reloadTab(tab.id) }
                    Button("Scarica scheda dalla memoria") { state.unloadPinnedTab(tab.id) }
                    Button("Rimuovi dagli Essenziali") { state.toggleEssentialTab(tab.id) }
                    Divider()
                    Button("Duplica scheda") { state.duplicateTab(tab.id) }
                    Menu("Sposta scheda") {
                        ForEach(state.workspaces.filter { $0.id != state.activeWorkspaceId }) { ws in
                            Button("\(ws.iconEmoji) \(ws.name)") { state.moveTab(tab.id, toWorkspace: ws.id) }
                        }
                    }
                    Button("Copia URL") {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = tab.url.absoluteString
                        #endif
                    }
                    Divider()
                    Button("Add Route for Domain") { state.addRouteForTab(tab.id) }
                    Button("Edit Essential URL (Sostituisci con attuale)") { state.replacePinnedURLWithCurrent(tab.id) }
                    Button("Resetta Scheda Essenziale") { state.resetPinnedTab(tab.id) }
                }
            }
        }
    }
    
    @ViewBuilder
    private func pinnedIcon(for tab: ZenTab) -> some View {
        ZenFaviconView(url: tab.url, size: 20)
    }
    
    // MARK: - Row 4: Workspace Indicator Header
    private func workspaceHeader(accent: Color) -> some View {
        Menu {
            ForEach(state.workspaces) { ws in
                Button(action: { state.switchWorkspace(to: ws.id) }) {
                    Label(ws.name, systemImage: ws.iconSystemName)
                }
            }
            Divider()
            Button("Nuova scheda") { state.createTab() }
            Button("Chiudi schede non fissate", role: .destructive) { state.closeAllUnpinnedTabs() }
        } label: {
            HStack(spacing: 6) {
                Text(state.currentWorkspace.iconEmoji)
                    .font(.system(size: 13))
                
                Text(state.currentWorkspace.name)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(ZenTokens.primaryText.opacity(0.9))
                    .lineLimit(1)
                
                Spacer()
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Row 5: Collapsible Folder + Context Menu (Image 2)
    private func folderView(name: String, accent: Color) -> some View {
        let isOpen = state.isFolderOpen(name)
        let items = state.tabs(inFolder: name)
        
        return VStack(alignment: .leading, spacing: 3) {
            Button(action: {
                withAnimation(.easeInOut(duration: 0.18)) {
                    state.toggleFolder(name)
                }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: isOpen ? "folder.fill" : "folder")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(accent)
                    
                    Text(name)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(accent)
                    
                    Spacer()
                }
                .padding(.horizontal, 6)
                .frame(height: 26)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu {
                // Menu 2: Tasto destro sulle Cartelle (1:1 con Zen Desktop)
                Button("Rinomina cartella") {
                    renameFolderText = name
                    folderToRename = name
                }
                Divider()
                Button("Scarica tutte le schede") { state.unloadFolderTabs(name) }
                Divider()
                Menu("Cambia Spazio...") {
                    ForEach(state.workspaces.filter { $0.id != state.activeWorkspaceId }) { ws in
                        Button("\(ws.iconEmoji) \(ws.name)") { state.moveFolder(name, toWorkspace: ws.id) }
                    }
                }
                Divider()
                Button("Scompatta cartella") { state.ungroupFolder(name) }
                Button("Cancella cartella", role: .destructive) { state.deleteFolder(name) }
            }
            
            if isOpen {
                ForEach(items) { tab in
                    tabRow(tab: tab, accent: accent, isPinnedRow: true)
                        .padding(.leading, 8)
                }
            }
        }
    }
    
    private func splitFolderRow(leftTab: ZenTab, rightTab: ZenTab, accent: Color) -> some View {
        let isLeftActive = state.currentWorkspace.activeTabId == leftTab.id
        let isRightActive = state.currentWorkspace.activeTabId == rightTab.id
        let isSplitActive = state.isSplitViewActive && ((state.activeTab?.id == leftTab.id && state.secondaryTabId == rightTab.id) || (state.activeTab?.id == rightTab.id && state.secondaryTabId == leftTab.id))
        
        return HStack(spacing: 0) {
            Button(action: {
                state.selectTab(leftTab.id)
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "triangle.fill")
                        .font(.system(size: 9))
                        .foregroundColor(ZenTokens.secondaryText)
                    
                    Text("Codici -")
                        .font(.system(size: 11.5))
                        .foregroundColor(isLeftActive ? ZenTokens.primaryText : ZenTokens.primaryText.opacity(0.75))
                        .lineLimit(1)
                }
                .padding(.leading, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 28)
                .background(isLeftActive ? ZenTokens.activeTabBackground : Color.clear)
            }
            .buttonStyle(.plain)
            
            Rectangle()
                .fill(ZenTokens.borderColor)
                .frame(width: 1, height: 16)
            
            Button(action: {
                if isLeftActive || state.activeTab?.id == leftTab.id {
                    state.splitVertical(secondaryId: rightTab.id)
                } else {
                    state.selectTab(rightTab.id)
                }
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "triangle.fill")
                        .font(.system(size: 9))
                        .foregroundColor(ZenTokens.secondaryText)
                    
                    Text("Flowchart")
                        .font(.system(size: 11.5))
                        .foregroundColor(isRightActive ? ZenTokens.primaryText : ZenTokens.primaryText.opacity(0.75))
                        .lineLimit(1)
                }
                .padding(.leading, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 28)
                .background(isRightActive ? ZenTokens.activeTabBackground : Color.clear)
            }
            .buttonStyle(.plain)
        }
        .frame(height: 28)
        .background(isSplitActive ? ZenTokens.hoverBackground : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
    
    private func folderTabItem(tab: ZenTab) -> some View {
        let isActive = state.currentWorkspace.activeTabId == tab.id
        
        return Button(action: { state.selectTab(tab.id) }) {
            HStack(spacing: 6) {
                if tab.title.contains("UniBA") || tab.title.contains("Elearning") {
                    Image(systemName: "clock")
                        .font(.system(size: 10.5))
                        .foregroundColor(ZenTokens.secondaryText)
                } else {
                    Image(systemName: "triangle.fill")
                        .font(.system(size: 9))
                        .foregroundColor(ZenTokens.secondaryText)
                }
                
                Text(tab.title)
                    .font(.system(size: 11.5, weight: isActive ? .medium : .regular))
                    .foregroundColor(isActive ? ZenTokens.primaryText : ZenTokens.primaryText.opacity(0.75))
                    .lineLimit(1)
                
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(isActive ? ZenTokens.activeTabBackground : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Row 7: Unpinned Normal Tabs
    private func unpinnedTabsList(accent: Color) -> some View {
        VStack(spacing: 3) {
            ForEach(state.unpinnedTabs) { tab in
                tabRow(tab: tab, accent: accent, isPinnedRow: false)
            }
        }
    }
    
    private func tabRow(tab: ZenTab, accent: Color, isPinnedRow: Bool) -> some View {
        let isActive = state.currentWorkspace.activeTabId == tab.id
        
        return HStack(spacing: 4) {
            Button(action: { state.selectTab(tab.id) }) {
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(isActive ? accent : Color.clear)
                        .frame(width: 3, height: 16)
                    
                    ZenFaviconView(url: tab.url, size: 15)
                        .frame(width: 18)
                    
                    Text(tab.title.isEmpty ? (tab.url.host ?? "Scheda") : tab.title)
                        .font(.system(size: 12, weight: isActive ? .medium : .regular))
                        .foregroundColor(isActive ? ZenTokens.primaryText : ZenTokens.primaryText.opacity(tab.isUnloaded ? 0.65 : 0.82))
                        .lineLimit(1)
                    
                    Spacer(minLength: 2)
                }
                .frame(maxWidth: .infinity, minHeight: state.isHardwareKeyboardActive ? 32 : 38, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            
            if !isPinnedRow || isActive {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(ZenTokens.secondaryText)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
                    .highPriorityGesture(
                        TapGesture().onEnded {
                            state.closeTab(tab.id)
                        }
                    )
            }
        }
        .padding(.horizontal, 6)
        .background(isActive ? ZenTokens.activeTabBackground : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .contextMenu {
            // Menu 3 & 4: Schede normali vs Schede pinnate (1:1 con Zen Desktop)
            Button("Nuova scheda sotto") { state.createTabBelow(tab.id) }
            Menu("Move to Folder...") {
                ForEach(state.folderNames, id: \.self) { f in
                    Button(f) { state.moveTab(tab.id, toFolder: f) }
                }
                if tab.folderName != nil {
                    Button("Rimuovi dalla cartella") { state.moveTab(tab.id, toFolder: nil) }
                }
                Divider()
                Button("+ Nuova cartella...") {
                    newFolderText = ""
                    tabForNewFolder = tab.id
                }
            }
            Button("Aggiungi vista divisa...") { state.splitVertical(secondaryId: tab.id) }
            Divider()
            Button("Ricarica scheda") { state.reloadTab(tab.id) }
            Button("Aggiungi agli Essenziali (\(state.essentialTabs.count) / 12 slot riempiti)") {
                state.toggleEssentialTab(tab.id)
            }
            Divider()
            if isPinnedRow {
                Button("Rilascia scheda") { state.togglePinTab(tab.id) }
            } else {
                Button("Appunta scheda") { state.togglePinTab(tab.id) }
                Button("Scarica scheda dalla memoria") { state.unloadTab(tab.id) }
            }
            Button("Duplica scheda") { state.duplicateTab(tab.id) }
            Divider()
            Menu("Sposta scheda") {
                ForEach(state.workspaces.filter { $0.id != state.activeWorkspaceId }) { ws in
                    Button("\(ws.iconEmoji) \(ws.name)") { state.moveTab(tab.id, toWorkspace: ws.id) }
                }
            }
            Button("Copia URL") {
                #if canImport(UIKit)
                UIPasteboard.general.string = tab.url.absoluteString
                #endif
            }
            Divider()
            Button("Chiudi scheda", role: .destructive) { state.closeTab(tab.id) }
            if !isPinnedRow {
                Button("Chiudi altre schede") { state.closeOtherUnpinnedTabs(except: tab.id) }
            }
            Button("Riapri scheda chiusa") { state.reopenLastClosedTab() }
            Divider()
            Button("Add Route for Domain") { state.addRouteForTab(tab.id) }
            if isPinnedRow {
                Button("Sostituisci URL fissato con attuale") { state.replacePinnedURLWithCurrent(tab.id) }
                Button("Resetta Scheda Bloccata") { state.resetPinnedTab(tab.id) }
            }
        }
    }
    
    // MARK: - Row 8: Bottom Dock Footer
    @ViewBuilder
    private func bottomDock(isExpanded: Bool, accent: Color) -> some View {
        if isExpanded {
            HStack(spacing: 8) {
                Button(action: { state.toggleStuffPanel() }) {
                    ZenLibraryIcon(color: state.isStuffPanelOpen ? accent : ZenTokens.primaryText.opacity(0.85))
                        .frame(width: 34, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                HStack(spacing: 8) {
                    ForEach(state.workspaces) { ws in
                        let isCurrent = state.activeWorkspaceId == ws.id
                        Button(action: { state.switchWorkspace(to: ws.id) }) {
                            Text(ws.iconEmoji)
                                .font(.system(size: 13))
                                .frame(width: 24, height: 24)
                                .opacity(isCurrent ? 1.0 : 0.55)
                        }
                        .buttonStyle(.plain)
                    }
                }
                
                Spacer()
                
                if state.showNewTabButtonInSidebar && !state.showNewTabButtonAtTop {
                    Button(action: { state.createTab() }) {
                        Image(systemName: "plus")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(accent)
                            .frame(width: 26, height: 26)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear.frame(width: 26, height: 26)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 4)
            .padding(.bottom, 16)
        } else {
            VStack(spacing: 6) {
                ForEach(state.workspaces) { ws in
                    Button(action: { state.switchWorkspace(to: ws.id) }) {
                        Text(ws.iconEmoji)
                            .font(.system(size: 14))
                            .frame(width: 32, height: 32)
                            .background(state.activeWorkspaceId == ws.id ? ZenTokens.hoverBackground : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                
                if state.showNewTabButtonInSidebar {
                    Button(action: { state.createTab() }) {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(accent)
                            .frame(width: 32, height: 32)
                            .background(ZenTokens.hoverBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 12)
        }
    }
    
    // MARK: - Compact Mode Tabs List
    private func compactTabsView(accent: Color) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 6) {
                ForEach(state.pinnedTabs) { tab in
                    Button(action: { state.selectTab(tab.id) }) {
                        pinnedIcon(for: tab)
                            .frame(width: 32, height: 32)
                            .background(state.currentWorkspace.activeTabId == tab.id ? ZenTokens.activeTabBackground : ZenTokens.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(state.currentWorkspace.activeTabId == tab.id ? accent : Color.clear, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
                
                Rectangle()
                    .fill(ZenTokens.borderColor)
                    .frame(height: 1)
                    .padding(.horizontal, 6)
                
                ForEach(state.unpinnedTabs) { tab in
                    Button(action: { state.selectTab(tab.id) }) {
                        ZenFaviconView(url: tab.url, size: 16)
                            .frame(width: 32, height: 32)
                            .background(state.currentWorkspace.activeTabId == tab.id ? ZenTokens.activeTabBackground : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }
    
    // MARK: - Zen Main Menu Popover (···)
    private func zenMainMenuPopover(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            menuRow(icon: "plus.rectangle.on.rectangle", title: "Nuova scheda", shortcut: "⌘T") {
                state.isMainMenuOpen = false
                state.createTab()
            }
            menuRow(icon: "sidebar.left", title: state.sidebarMode == .hidden ? "Mostra barra laterale" : "Nascondi barra laterale", shortcut: "⌘S") {
                state.isMainMenuOpen = false
                state.toggleSidebar()
            }
            
            Divider().background(ZenTokens.borderColor).padding(.vertical, 4)
            
            menuRow(icon: "clock.arrow.circlepath", title: "Cronologia", shortcut: nil) {
                state.isMainMenuOpen = false
                state.selectedStuffSection = .history
                state.isStuffPanelOpen = true
            }
            menuRow(icon: "arrow.down.circle", title: "Download", shortcut: nil) {
                state.isMainMenuOpen = false
                state.selectedStuffSection = .downloads
                state.isStuffPanelOpen = true
            }
            menuRow(icon: "wand.and.stars", title: "Dark Boost", shortcut: state.forceDarkBoostAllSites ? "ON" : nil) {
                state.forceDarkBoostAllSites.toggle()
            }
            
            let currentHost = state.activeTab?.url.host
            let ublockOn = ZenAdBlockEngine.shared.isAdBlockActive(for: currentHost)
            menuRow(
                icon: ublockOn ? "shield.checkered" : "shield.slash",
                title: currentHost != nil ? (ublockOn ? "uBlock: Attivo su sito" : "uBlock: Disattivato") : "uBlock AdBlock",
                shortcut: ublockOn ? "ON" : "OFF"
            ) {
                if let host = currentHost {
                    ZenAdBlockEngine.shared.toggleHost(host)
                } else {
                    ZenAdBlockEngine.shared.isEnabled.toggle()
                }
                state.reapplyExtensionsToAllWebViews(reloadActive: true)
            }
            
            Divider().background(ZenTokens.borderColor).padding(.vertical, 4)
            
            menuRow(icon: "magnifyingglass", title: "Trova nella pagina...", shortcut: "⌘F") {
                state.isMainMenuOpen = false
                withAnimation(ZenTokens.quickAnimation) {
                    state.isFindBarOpen = true
                }
            }
            
            // Zoom - 100% +
            HStack(spacing: 8) {
                Text("Zoom")
                    .font(.system(size: 13))
                    .foregroundColor(ZenTokens.primaryText)
                Spacer()
                Button(action: { state.zoomOut() }) {
                    Image(systemName: "minus")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .background(ZenTokens.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                
                Button(action: { state.resetZoom() }) {
                    Text("\(state.pageZoomPercentage)%")
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(accent)
                        .frame(minWidth: 44, minHeight: 28)
                }
                .buttonStyle(.plain)
                
                Button(action: { state.zoomIn() }) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .background(ZenTokens.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            
            Divider().background(ZenTokens.borderColor).padding(.vertical, 4)
            
            menuRow(icon: "gearshape", title: "Impostazioni", shortcut: "⌘,") {
                state.isMainMenuOpen = false
                state.isSettingsOpen = true
            }
        }
        .padding(10)
        .frame(width: 260)
        .background(ZenTokens.sidebarDark)
    }
    
    private func menuRow(icon: String, title: String, shortcut: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundColor(ZenTokens.secondaryText)
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 13))
                    .foregroundColor(ZenTokens.primaryText)
                Spacer()
                if let shortcut, state.isHardwareKeyboardActive || shortcut == "ON" {
                    Text(shortcut)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(ZenTokens.secondaryText)
                }
            }
            .padding(.horizontal, 10)
            .frame(minHeight: state.isHardwareKeyboardActive ? 34 : 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    
    @ViewBuilder
    private var sidebarEmptyContextMenu: some View {
        Button {
            state.toolbarLayout = (state.sidebarMode == .compact) ? .single : .collapsed
        } label: {
            Label("Abilita modalità compatta", systemImage: state.sidebarMode == .compact ? "checkmark" : "")
        }
        Divider()
        Button("Nuova scheda") { state.createTab() }
        Button("Nuova cartella") {
            newFolderText = ""
            isCreatingSidebarFolder = true
        }
        Menu("Cartella Dinamica") {
            Button("Gestisci regole di Routing...") {
                state.selectedStuffSection = .routing
                state.isStuffPanelOpen = true
            }
        }
        Divider()
        Button("Modifica Tema") { state.isSettingsOpen = true }
        Menu("Imposta Profilo") {
            ForEach(state.workspaces) { ws in
                Button {
                    state.switchWorkspace(to: ws.id)
                } label: {
                    Label("\(ws.iconEmoji) \(ws.name)", systemImage: ws.id == state.activeWorkspaceId ? "checkmark" : "")
                }
            }
        }
        Divider()
        Button("Ricarica scheda selezionata") { state.reload() }
        Button("Aggiungi scheda selezionata ai segnalibri...") { state.togglePinActiveTab() }
        Button("Pulisci schede non fissate", role: .destructive) { state.closeAllUnpinnedTabs() }
        Button("Riapri scheda chiusa") { state.reopenLastClosedTab() }
        Divider()
        Button {
            state.tabsOnRight.toggle()
        } label: {
            Label("Schede a destra", systemImage: state.tabsOnRight ? "checkmark" : "")
        }
    }
}

/// Exact vector replication of Zen Browser's `library.svg` (box + handle + star, circle, triangle)
public struct ZenLibraryIcon: View {
    public let color: Color
    
    public init(color: Color) {
        self.color = color
    }
    
    public var body: some View {
        Canvas { context, size in
            // Original viewBox is 4 4 24 24 (actually elements span ~5..20 in 24x24)
            let scale = min(size.width, size.height) / 18.0
            let dx = (size.width - 18.0 * scale) / 2.0 - 4.0 * scale
            let dy = (size.height - 18.0 * scale) / 2.0 - 4.0 * scale
            
            var t = CGAffineTransform(translationX: dx, y: dy)
            t = t.scaledBy(x: scale, y: scale)
            
            // 1. Box with handle cutout (evenodd)
            var box = Path()
            box.addRoundedRect(in: CGRect(x: 7.2, y: 12.5, width: 11.6, height: 8.2), cornerSize: CGSize(width: 2.8, height: 2.8))
            box.addRoundedRect(in: CGRect(x: 10.6, y: 13.8, width: 4.9, height: 1.5), cornerSize: CGSize(width: 0.75, height: 0.75))
            context.fill(box.applying(t), with: .color(color), style: FillStyle(eoFill: true))
            
            // 2. Small 4-point star / sparkle on left
            var star = Path()
            star.move(to: CGPoint(x: 10.0, y: 7.5))
            star.addLine(to: CGPoint(x: 10.8, y: 9.4))
            star.addLine(to: CGPoint(x: 12.6, y: 10.1))
            star.addLine(to: CGPoint(x: 10.8, y: 10.9))
            star.addLine(to: CGPoint(x: 10.0, y: 12.4))
            star.addLine(to: CGPoint(x: 9.2, y: 10.9))
            star.addLine(to: CGPoint(x: 7.4, y: 10.1))
            star.addLine(to: CGPoint(x: 9.2, y: 9.4))
            star.closeSubpath()
            context.fill(star.applying(t), with: .color(color))
            
            // 3. Circle in top-center
            let circle = Path(ellipseIn: CGRect(x: 13.0, y: 5.2, width: 2.2, height: 2.2))
            context.fill(circle.applying(t), with: .color(color))
            
            // 4. Triangle on right
            var tri = Path()
            tri.move(to: CGPoint(x: 15.6, y: 7.6))
            tri.addLine(to: CGPoint(x: 18.4, y: 9.2))
            tri.addLine(to: CGPoint(x: 15.6, y: 10.8))
            tri.closeSubpath()
            context.fill(tri.applying(t), with: .color(color))
        }
        .frame(width: 18, height: 18)
    }
}
