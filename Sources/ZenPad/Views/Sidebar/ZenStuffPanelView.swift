import SwiftUI

/// Replicates Zen Desktop's Stuff / Library Drawer (Routing, Media, Downloads, Boosts, Spaces, History)
public struct ZenStuffPanelView: View {
    @ObservedObject var state: ZenStateManager
    @State private var searchQuery: String = ""
    @State private var newRoutePattern: String = ""
    @State private var showNewRouteField: Bool = false
    @State private var newSpaceName: String = ""
    @State private var showNewSpaceField: Bool = false
    @State private var isEditingRail: Bool = false
    
    public init(state: ZenStateManager) {
        self.state = state
    }
    
    private var panelWidth: CGFloat {
        state.selectedStuffSection == .spaces ? 430 : 340
    }
    
    public var body: some View {
        let accent = state.activeAccentColor
        
        HStack(spacing: 0) {
            // MARK: - Left Vertical Icon Rail
            VStack(spacing: 6) {
                Spacer(minLength: 16)
                
                let sectionsToShow = isEditingRail
                    ? ZenStuffSection.allCases
                    : ZenStuffSection.allCases.filter { !state.hiddenStuffSections.contains($0.rawValue) }
                
                ForEach(sectionsToShow) { section in
                    let isSelected = state.selectedStuffSection == section
                    let isHidden = state.hiddenStuffSections.contains(section.rawValue)
                    Button(action: {
                        if isEditingRail {
                            withAnimation(ZenTokens.quickAnimation) {
                                if isHidden {
                                    state.hiddenStuffSections.remove(section.rawValue)
                                } else if state.hiddenStuffSections.count < ZenStuffSection.allCases.count - 1 {
                                    state.hiddenStuffSections.insert(section.rawValue)
                                    if state.selectedStuffSection == section,
                                       let firstVisible = ZenStuffSection.allCases.first(where: { !state.hiddenStuffSections.contains($0.rawValue) }) {
                                        state.selectedStuffSection = firstVisible
                                    }
                                }
                            }
                        } else {
                            withAnimation(ZenTokens.quickAnimation) {
                                state.selectedStuffSection = section
                                searchQuery = ""
                            }
                        }
                    }) {
                        ZStack(alignment: .topLeading) {
                            VStack(spacing: 4) {
                                Image(systemName: section.icon)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(isEditingRail ? (isHidden ? ZenTokens.secondaryText : accent) : (isSelected ? accent : ZenTokens.secondaryText))
                                Text(section.rawValue)
                                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                                    .foregroundColor(isHidden ? ZenTokens.secondaryText.opacity(0.6) : ZenTokens.primaryText)
                                    .lineLimit(1)
                            }
                            .frame(width: 62, height: 52)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isSelected && !isEditingRail ? ZenTokens.activeTabBackground : Color.clear)
                            )
                            .overlay(
                                Group {
                                    if isEditingRail {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(ZenTokens.secondaryText.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                                    }
                                }
                            )
                            
                            if isEditingRail {
                                Image(systemName: isHidden ? "plus" : "xmark")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundColor(.white.opacity(0.9))
                                    .frame(width: 16, height: 16)
                                    .background(Circle().fill(Color(white: 0.25)))
                                    .offset(x: -4, y: -4)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                
                Spacer()
                
                // Bottom-left action bar: ←  🖌 (senza il tasto destro inutile)
                HStack(spacing: 14) {
                    Button(action: {
                        withAnimation(ZenTokens.springAnimation) {
                            isEditingRail = false
                            state.isStuffPanelOpen = false
                        }
                    }) {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(ZenTokens.secondaryText)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    
                    Button(action: {
                        withAnimation(ZenTokens.quickAnimation) {
                            isEditingRail.toggle()
                        }
                    }) {
                        Image(systemName: "paintbrush.fill")
                            .font(.system(size: 13))
                            .foregroundColor(isEditingRail ? accent : ZenTokens.secondaryText)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 14)
            }
            .frame(width: 74)
            .background(ZenTokens.sidebarDark)
            
            // MARK: - Right Content Pane
            VStack(spacing: 0) {
                switch state.selectedStuffSection {
                case .routing:
                    routingView(accent: accent)
                case .media:
                    mediaView(accent: accent)
                case .downloads:
                    downloadsView(accent: accent)
                case .boosts:
                    boostsView(accent: accent)
                case .spaces:
                    spacesView(accent: accent)
                case .history:
                    historyView(accent: accent)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ZenTokens.backgroundDark)
        }
        .frame(width: panelWidth)
        .overlay(
            Rectangle()
                .fill(ZenTokens.borderColor)
                .frame(width: 1),
            alignment: state.tabsOnRight ? .leading : .trailing
        )
    }
    
    // MARK: - 1. Routing
    private func routingView(accent: Color) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                searchField(placeholder: "Search routes")
                Button(action: { showNewRouteField.toggle() }) {
                    Text("+ New")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(ZenTokens.primaryText)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(ZenTokens.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            
            if showNewRouteField {
                HStack(spacing: 6) {
                    TextField("es. github.com", text: $newRoutePattern)
                        .font(.system(size: 12))
                        .padding(6)
                        .background(ZenTokens.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    Button("Salva") {
                        state.addRouteRule(pattern: newRoutePattern, workspaceId: state.activeWorkspaceId)
                        newRoutePattern = ""
                        showNewRouteField = false
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(accent)
                }
                .padding(.horizontal, 12)
            }
            
            let filtered = state.routeRules.filter {
                searchQuery.isEmpty || $0.pattern.localizedCaseInsensitiveContains(searchQuery)
            }
            
            if filtered.isEmpty {
                Spacer()
                Text("Routes send links to the space you keep them in. Add one for a site you always open in the same place.")
                    .font(.system(size: 12))
                    .foregroundColor(ZenTokens.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(filtered) { rule in
                            let ws = state.workspaces.first(where: { $0.id == rule.workspaceId })
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rule.pattern)
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundColor(ZenTokens.primaryText)
                                    Text("→ \(ws?.iconEmoji ?? "") \(ws?.name ?? "Space")")
                                        .font(.system(size: 11))
                                        .foregroundColor(ZenTokens.secondaryText)
                                }
                                Spacer()
                                Button(action: { state.deleteRouteRule(rule.id) }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12))
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(10)
                            .background(ZenTokens.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }
            
            VStack(alignment: .leading, spacing: 6) {
                Text("Default route for external links")
                    .font(.system(size: 11))
                    .foregroundColor(ZenTokens.secondaryText)
                Picker("Default route", selection: $state.defaultExternalRoute) {
                    Text("Most recent space").tag("Most recent space")
                    ForEach(state.workspaces) { ws in
                        Text("\(ws.iconEmoji) \(ws.name)").tag(ws.name)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .frame(height: 32)
                .background(ZenTokens.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(12)
        }
    }
    
    // MARK: - 2. Media
    private func mediaView(accent: Color) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                searchField(placeholder: "Search Media...")
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            
            let items = state.mediaItems.filter {
                searchQuery.isEmpty || $0.title.localizedCaseInsensitiveContains(searchQuery)
            }
            if items.isEmpty {
                Spacer()
                Text("Nessun elemento multimediale salvato")
                    .font(.system(size: 12))
                    .foregroundColor(ZenTokens.secondaryText)
                Spacer()
            } else {
                let cols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
                ScrollView {
                    LazyVGrid(columns: cols, spacing: 8) {
                        ForEach(items) { item in
                            Button(action: {
                                if let url = item.url { state.openURLFromStuff(url) }
                            }) {
                                VStack(spacing: 8) {
                                    Image(systemName: item.systemIcon)
                                        .font(.system(size: 24))
                                        .foregroundColor(accent)
                                    Text(item.title)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(ZenTokens.primaryText)
                                        .lineLimit(1)
                                    Text(item.subtitle)
                                        .font(.system(size: 10))
                                        .foregroundColor(ZenTokens.secondaryText)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 100)
                                .padding(8)
                                .background(ZenTokens.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                }
            }
        }
    }
    
    // MARK: - 3. Downloads
    private func downloadsView(accent: Color) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                searchField(placeholder: "Cerca nei download...")
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            
            let filteredDownloads = state.downloads.filter {
                searchQuery.isEmpty || $0.filename.localizedCaseInsensitiveContains(searchQuery) || $0.sourceHost.localizedCaseInsensitiveContains(searchQuery)
            }
            if filteredDownloads.isEmpty {
                Spacer()
                Text("Nessun download")
                    .font(.system(size: 12))
                    .foregroundColor(ZenTokens.secondaryText)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(filteredDownloads) { item in
                            Button(action: {
                                if let url = item.url { state.openURLFromStuff(url) }
                            }) {
                                HStack(spacing: 10) {
                                    Image(systemName: "doc.fill")
                                        .font(.system(size: 16))
                                        .foregroundColor(accent)
                                        .frame(width: 24)
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.filename)
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundColor(ZenTokens.primaryText)
                                            .lineLimit(1)
                                        Text("\(item.sizeText) — \(item.sourceHost) — \(item.dateText)")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(ZenTokens.secondaryText)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(ZenTokens.hoverBackground.opacity(0.4))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                }
            }
        }
    }
    
    // MARK: - 4. Boosts
    private func boostsView(accent: Color) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                searchField(placeholder: "Search Boosts...")
                Button(action: { state.addBoostForActiveSite() }) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(accent)
                        .frame(width: 30, height: 30)
                        .background(ZenTokens.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            
            ScrollView {
                VStack(spacing: 8) {
                    // Global Dark Boost Toggle
                    HStack(spacing: 10) {
                        Image(systemName: "moon.stars.fill")
                            .font(.system(size: 14))
                            .foregroundColor(accent)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Dark Boost su tutti i siti")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(ZenTokens.primaryText)
                            Text("Forza tema scuro su tutte le pagine web")
                                .font(.system(size: 10))
                                .foregroundColor(ZenTokens.secondaryText)
                        }
                        Spacer()
                        Toggle("", isOn: $state.forceDarkBoostAllSites)
                            .labelsHidden()
                            .tint(accent)
                            .scaleEffect(0.85)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(ZenTokens.cardDark)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(state.forceDarkBoostAllSites ? accent.opacity(0.6) : ZenTokens.borderColor, lineWidth: 1)
                    )
                    
                    ForEach(state.boosts.filter {
                        searchQuery.isEmpty || $0.domain.localizedCaseInsensitiveContains(searchQuery)
                    }) { boost in
                        HStack(spacing: 10) {
                            Image(systemName: "globe")
                                .font(.system(size: 15))
                                .foregroundColor(boost.isEnabled ? accent : .secondary)
                                .frame(width: 26, height: 26)
                                .background(ZenTokens.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                            
                            VStack(alignment: .leading, spacing: 1) {
                                Text(boost.title)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(ZenTokens.primaryText)
                                Text(boost.domain)
                                    .font(.system(size: 10.5))
                                    .foregroundColor(ZenTokens.secondaryText)
                            }
                            
                            Spacer()
                            
                            Button(action: { state.deleteBoost(boost.id) }) {
                                Image(systemName: "trash")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                            
                            Toggle("", isOn: Binding(
                                get: { boost.isEnabled },
                                set: { _ in state.toggleBoost(boost.id) }
                            ))
                            .labelsHidden()
                            .tint(accent)
                            .scaleEffect(0.8)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(ZenTokens.elevatedSurface.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
    }
    
    // MARK: - 5. Spaces
    private func spacesView(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if showNewSpaceField {
                HStack(spacing: 8) {
                    TextField("Nome nuovo Space...", text: $newSpaceName)
                        .font(.system(size: 12))
                        .padding(6)
                        .background(ZenTokens.elevatedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    Button("Crea") {
                        state.createSpace(name: newSpaceName)
                        newSpaceName = ""
                        showNewSpaceField = false
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(accent)
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)
            }
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(state.workspaces) { ws in
                        let isCurrent = state.activeWorkspaceId == ws.id
                        let wsTabs = ws.tabIds.compactMap { state.allTabs[$0] }.filter { !$0.isPinned }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("\(ws.iconEmoji) \(ws.name)")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(ZenTokens.primaryText)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "pencil")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                            
                            ScrollView(.vertical, showsIndicators: false) {
                                VStack(alignment: .leading, spacing: 5) {
                                    ForEach(wsTabs) { tab in
                                        Button(action: {
                                            state.switchWorkspace(to: ws.id)
                                            state.selectTab(tab.id)
                                            withAnimation(ZenTokens.springAnimation) {
                                                state.isStuffPanelOpen = false
                                            }
                                        }) {
                                            HStack(spacing: 6) {
                                                ZenFaviconView(url: tab.url, size: 12)
                                                Text(tab.title)
                                                    .font(.system(size: 11))
                                                    .foregroundColor(ZenTokens.primaryText.opacity(0.85))
                                                    .lineLimit(1)
                                                Spacer()
                                            }
                                            .padding(.vertical, 3)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            
                            Spacer()
                        }
                        .padding(12)
                        .frame(width: 155)
                        .frame(maxHeight: .infinity)
                        .background(ZenTokens.cardDark)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(isCurrent ? accent : ZenTokens.borderColor, lineWidth: isCurrent ? 1.5 : 1)
                        )
                        .onTapGesture {
                            state.switchWorkspace(to: ws.id)
                        }
                    }
                    
                    // + Create Space button
                    Button(action: { showNewSpaceField.toggle() }) {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(ZenTokens.primaryText)
                            .frame(width: 32, height: 32)
                            .background(ZenTokens.elevatedSurface)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 140)
                }
                .padding(12)
            }
        }
    }
    
    // MARK: - 6. History
    private func historyView(accent: Color) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                searchField(placeholder: "Search History...")
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            
            let filteredHistory = state.browsingHistory.filter {
                searchQuery.isEmpty ||
                $0.title.localizedCaseInsensitiveContains(searchQuery) ||
                $0.url.absoluteString.localizedCaseInsensitiveContains(searchQuery)
            }
            if filteredHistory.isEmpty {
                Spacer()
                Text("Nessuna cronologia di navigazione")
                    .font(.system(size: 12))
                    .foregroundColor(ZenTokens.secondaryText)
                Spacer()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(filteredHistory) { entry in
                            HStack(spacing: 8) {
                                ZenFaviconView(url: entry.url, size: 14)
                                
                                Button(action: { state.openURLFromStuff(entry.url) }) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(entry.title)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(ZenTokens.primaryText)
                                            .lineLimit(1)
                                        Text(entry.url.host ?? entry.url.absoluteString)
                                            .font(.system(size: 10.5))
                                            .foregroundColor(ZenTokens.secondaryText)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                }
                                .buttonStyle(.plain)
                                
                                Button(action: { state.deleteHistoryEntry(entry.id) }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(ZenTokens.hoverBackground.opacity(0.45))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                }
            }
        }
    }
    
    private func searchField(placeholder: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundColor(ZenTokens.secondaryText)
            TextField(placeholder, text: $searchQuery)
                .font(.system(size: 12))
                .foregroundColor(ZenTokens.primaryText)
        }
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(ZenTokens.elevatedSurface)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
