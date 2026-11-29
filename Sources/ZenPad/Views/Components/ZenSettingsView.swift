import SwiftUI
import UniformTypeIdentifiers
#if canImport(PhotosUI)
import PhotosUI
#endif
#if canImport(UIKit)
import UIKit
#endif

public struct ZenSettingsView: View {
    @ObservedObject var state: ZenStateManager
    @ObservedObject private var adBlock = ZenAdBlockEngine.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var currentColorScheme
    @State private var selectedTab: SettingsTab = .appearance
    @State private var searchText: String = ""
    @State private var dataClearedFeedback: Bool = false
    @State private var isImportingUserscript: Bool = false
    @State private var showNewScriptEditor: Bool = false
    @State private var newScriptName: String = ""
    @State private var newScriptMatch: String = "*"
    @State private var newScriptBody: String = ""
    @State private var newBlockedDomain: String = ""
    #if canImport(PhotosUI)
    @State private var selectedWallpaperItem: PhotosPickerItem? = nil
    #endif
    @State private var customHue: Double = 0.25
    @State private var customBrightness: Double = 0.72
    @State private var expandedShortcutGroups: Set<String> = ["File", "Barra laterale", "Modalità Compatta", "Dividi Vista"]
    
    public enum SettingsTab: String, CaseIterable, Identifiable {
        case appearance = "Aspetto"
        case tabs = "Gestione Schede"
        case shortcuts = "Tasti Scorciatoie"
        case mods = "Zen Mod"
        case extensions = "Estensioni e uBlock"
        case sync = "Account e sincronizzazione"
        case search = "Ricerca"
        case privacy = "Privacy e sicurezza"
        case advanced = "Avanzate e prestazioni"
        case about = "Informazioni su Zen"
        
        var icon: String {
            switch self {
            case .appearance: return "display"
            case .tabs: return "sidebar.left"
            case .shortcuts: return "keyboard"
            case .mods: return "paintpalette.fill"
            case .extensions: return "puzzlepiece.extension.fill"
            case .sync: return "person.crop.circle"
            case .search: return "magnifyingglass"
            case .privacy: return "lock.shield.fill"
            case .advanced: return "slider.horizontal.3"
            case .about: return "info.circle.fill"
            }
        }
        
        var keywords: String {
            switch self {
            case .appearance: return "aspetto tema scuro chiaro sistema colori ipad matugen barra destra sidebar"
            case .tabs: return "schede fissate pinned essentials unload chiudi workspace cartelle larghezza"
            case .shortcuts: return "tastiera scorciatoie cmd shortcuts"
            case .mods: return "mod angoli arrotondati padding floating"
            case .extensions: return "estensioni ublock adblock adblocker userscript tampermonkey script filtri"
            case .sync: return "account sync sincronizzazione importa"
            case .search: return "ricerca duckduckgo google ecosia bing suggerimenti"
            case .privacy: return "privacy sicurezza tracking cookie dati cancella"
            case .advanced: return "avanzate prestazioni scorrimento pip aptico"
            case .about: return "informazioni zenpad versione"
            }
        }
        
        public var id: String { rawValue }
    }
    
    public init(state: ZenStateManager) {
        self.state = state
    }
    
    private var filteredTabs: [SettingsTab] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return SettingsTab.allCases }
        return SettingsTab.allCases.filter {
            $0.rawValue.lowercased().contains(q) || $0.keywords.contains(q)
        }
    }
    
    public var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                // MARK: - Left Settings Sidebar
                settingsSidebar
                    .frame(width: 230)
                    .background(ZenTokens.sidebarDark)
                
                Divider()
                    .background(ZenTokens.borderColor)
                
                // MARK: - Main Content Area
                VStack(spacing: 0) {
                    settingsSearchBar
                        .padding(.horizontal, 24)
                        .padding(.top, 16)
                        .padding(.bottom, 12)
                    
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 18) {
                            switch selectedTab {
                            case .appearance:
                                appearancePane
                            case .tabs:
                                tabsManagementPane
                            case .shortcuts:
                                shortcutsPane
                            case .mods:
                                modsPane
                            case .extensions:
                                extensionsPane
                            case .sync:
                                syncPane
                            case .search:
                                searchPane
                            case .privacy:
                                privacyPane
                            case .advanced:
                                advancedPane
                            case .about:
                                aboutPane
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 32)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .background(ZenTokens.backgroundDark)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Chiudi") {
                        dismiss()
                    }
                    .foregroundColor(state.activeAccentColor)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onChange(of: searchText) { _, newValue in
            if !newValue.isEmpty, let firstMatch = filteredTabs.first {
                selectedTab = firstMatch
            }
        }
        .fileImporter(
            isPresented: $isImportingUserscript,
            allowedContentTypes: [.javaScript, .plainText],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let fileURL = urls.first {
                let accessed = fileURL.startAccessingSecurityScopedResource()
                defer { if accessed { fileURL.stopAccessingSecurityScopedResource() } }
                if let content = try? String(contentsOf: fileURL, encoding: .utf8) {
                    let parsed = ZenUserscript.parseUserJS(source: content, fallbackName: fileURL.deletingPathExtension().lastPathComponent)
                    adBlock.userscripts.insert(parsed, at: 0)
                    state.reapplyExtensionsToAllWebViews(reloadActive: true)
                }
            }
        }
    }
    
    // MARK: - Settings Sidebar
    private var settingsSidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Circle()
                    .fill(state.activeAccentColor)
                    .frame(width: 10, height: 10)
                
                Text("Impostazioni")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(ZenTokens.primaryText)
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)
            .padding(.bottom, 14)
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 2) {
                    let tabs = filteredTabs
                    let group1: [SettingsTab] = [.appearance, .tabs, .shortcuts, .mods, .extensions]
                    let group2: [SettingsTab] = [.sync, .search, .privacy, .advanced, .about]
                    
                    ForEach(group1.filter { tabs.contains($0) }) { tab in
                        sidebarCategoryItem(tab)
                    }
                    
                    if !group1.filter({ tabs.contains($0) }).isEmpty && !group2.filter({ tabs.contains($0) }).isEmpty {
                        Divider()
                            .background(ZenTokens.borderColor)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 8)
                    }
                    
                    ForEach(group2.filter { tabs.contains($0) }) { tab in
                        sidebarCategoryItem(tab)
                    }
                }
                .padding(.horizontal, 8)
            }
            
            Spacer()
        }
    }
    
    private func sidebarCategoryItem(_ tab: SettingsTab) -> some View {
        Button(action: { selectedTab = tab }) {
            HStack(spacing: 10) {
                Image(systemName: tab.icon)
                    .font(.system(size: 13))
                    .foregroundColor(selectedTab == tab ? state.activeAccentColor : ZenTokens.secondaryText)
                    .frame(width: 20)
                
                Text(tab.rawValue)
                    .font(.system(size: 13, weight: selectedTab == tab ? .semibold : .regular))
                    .foregroundColor(selectedTab == tab ? ZenTokens.primaryText : ZenTokens.primaryText.opacity(0.78))
                
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(selectedTab == tab ? ZenTokens.activeTabBackground : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Search Bar
    private var settingsSearchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13))
                .foregroundColor(ZenTokens.secondaryText)
            
            TextField("Cerca nelle impostazioni", text: $searchText)
                .font(.system(size: 13.5))
                .foregroundColor(ZenTokens.primaryText)
            
            if !searchText.isEmpty {
                Button(action: { searchText = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(ZenTokens.cardDark)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(state.activeAccentColor.opacity(0.55), lineWidth: 1)
        )
    }
    
    // MARK: - 1. PANE: Aspetto (Appearance)
    private var appearancePane: some View {
        VStack(alignment: .leading, spacing: 18) {
            paneTitle("Aspetto", icon: "display")
            
            // Layout Toolbar (Single / Multiple / Collapsed)
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Disposizione della barra degli strumenti")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(ZenTokens.primaryText)
                    
                    HStack(spacing: 12) {
                        Button(action: { state.toolbarLayout = .single }) {
                            layoutOptionCard(title: "Barra singola", subtitle: "Interna alla sidebar", icon: "sidebar.left", isSelected: state.toolbarLayout == .single)
                        }
                        .buttonStyle(.plain)
                        
                        Button(action: { state.toolbarLayout = .multiple }) {
                            layoutOptionCard(title: "Barra multipla", subtitle: "Header sopra il web", icon: "rectangle.topthird.inset.filled", isSelected: state.toolbarLayout == .multiple)
                        }
                        .buttonStyle(.plain)
                        
                        Button(action: { state.toolbarLayout = .collapsed }) {
                            layoutOptionCard(title: "Collassata", subtitle: "Icone minime", icon: "rectangle.split.1x2", isSelected: state.toolbarLayout == .collapsed)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    Divider().background(ZenTokens.borderColor).padding(.vertical, 4)
                    
                    Toggle("Posiziona la barra delle schede a destra", isOn: $state.tabsOnRight)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Toggle("Mostra pulsante Nuova Scheda nella barra verticale", isOn: $state.showNewTabButtonInSidebar)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                    
                    if state.showNewTabButtonInSidebar {
                        Toggle("Mostra pulsante Nuova Scheda in alto", isOn: $state.showNewTabButtonAtTop)
                            .font(.system(size: 13))
                            .tint(state.activeAccentColor)
                            .foregroundColor(ZenTokens.primaryText)
                    }
                }
            }
            
            // Colori iPad / Matugen / Custom
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Colori e Accento")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Picker("Sorgente Colore", selection: $state.accentSource) {
                        ForEach(ZenAccentSource.allCases) { src in
                            Text(src.label).tag(src)
                        }
                    }
                    .pickerStyle(.segmented)
                    
                    if state.accentSource == .ipadSystem {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(state.activeAccentColor)
                                .frame(width: 24, height: 24)
                            Text("Usa la trasparenza nativa (.ultraThinMaterial) e il colore di sistema iPadOS.")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    } else if state.accentSource == .matugenGold {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(ZenTokens.matugenGold)
                                .frame(width: 24, height: 24)
                            Text("Oro Matugen (#dea136) sincronizzato con il profilo Zen del portatile.")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            // Rainbow Hue Slider stile iPadOS Personalizza -> Tonalità
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Tonalità (stile Personalizza iPadOS)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.secondary)
                                
                                ZStack {
                                    LinearGradient(
                                        colors: [.red, .yellow, .green, .cyan, .blue, .purple, .pink, .red],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                    .frame(height: 16)
                                    .clipShape(Capsule())
                                    
                                    Slider(value: $customHue, in: 0...1)
                                        .tint(.clear)
                                        .onChange(of: customHue) { _, newHue in
                                            state.customAccentColor = Color(hue: newHue, saturation: 0.45, brightness: customBrightness)
                                        }
                                }
                                
                                ZStack {
                                    LinearGradient(
                                        colors: [Color(hue: customHue, saturation: 0.45, brightness: 0.25), .white],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                    .frame(height: 16)
                                    .clipShape(Capsule())
                                    
                                    Slider(value: $customBrightness, in: 0.35...1.0)
                                        .tint(.clear)
                                        .onChange(of: customBrightness) { _, newBr in
                                            state.customAccentColor = Color(hue: customHue, saturation: 0.45, brightness: newBr)
                                        }
                                }
                            }
                            
                            ColorPicker("Oppure scegli con pipetta", selection: $state.customAccentColor, supportsOpacity: false)
                                .font(.system(size: 13))
                                .foregroundColor(ZenTokens.primaryText)
                            
                            #if canImport(PhotosUI)
                            let accent = state.activeAccentColor
                            PhotosPicker(selection: $selectedWallpaperItem, matching: .images) {
                                HStack(spacing: 8) {
                                    Image(systemName: "photo.on.rectangle.angled")
                                    Text("Estrai automaticamente dallo sfondo iPad (stile Matugen)")
                                        .font(.system(size: 12.5, weight: .medium))
                                }
                                .foregroundColor(accent)
                                .padding(.vertical, 6)
                            }
                            .onChange(of: selectedWallpaperItem) { _, newItem in
                                guard let newItem else { return }
                                Task {
                                    if let data = try? await newItem.loadTransferable(type: Data.self),
                                       let uiImage = UIImage(data: data),
                                       let extracted = extractDominantColor(from: uiImage) {
                                        await MainActor.run {
                                            state.customAccentColor = Color(uiColor: extracted)
                                        }
                                    }
                                }
                            }
                            #endif
                        }
                    }
                    
                    Divider().background(ZenTokens.borderColor).padding(.vertical, 4)
                    
                    Toggle("Mostra grana texture Zen di sfondo", isOn: $state.showBackgroundGrain)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                }
            }
            
            // Tema Sistema / Chiaro / Scuro + Indicatore Live
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Tema e aspetto dei siti web")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(ZenTokens.primaryText)
                        Spacer()
                        // Badge live per verificare subito se Sistema segue iPadOS!
                        HStack(spacing: 5) {
                            Circle()
                                .fill(currentColorScheme == .dark ? Color.indigo : Color.orange)
                                .frame(width: 8, height: 8)
                            Text(currentColorScheme == .dark ? "Attivo: Scuro" : "Attivo: Chiaro")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ZenTokens.elevatedSurface)
                        .clipShape(Capsule())
                    }
                    
                    Text("Se imposti \"Sistema\", ZenPad e tutti i siti web cambiano automaticamente quando attivi la Modalità Chiara o Scura dal Centro di Controllo dell'iPad.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 12) {
                        Button(action: { state.appearanceMode = .system }) {
                            layoutOptionCard(title: "Sistema", subtitle: "Segue iPadOS", icon: "circle.lefthalf.filled", isSelected: state.appearanceMode == .system)
                        }
                        .buttonStyle(.plain)
                        
                        Button(action: { state.appearanceMode = .light }) {
                            layoutOptionCard(title: "Chiaro", subtitle: "Light", icon: "sun.max.fill", isSelected: state.appearanceMode == .light)
                        }
                        .buttonStyle(.plain)
                        
                        Button(action: { state.appearanceMode = .dark }) {
                            layoutOptionCard(title: "Scuro", subtitle: "Dark OLED", icon: "moon.fill", isSelected: state.appearanceMode == .dark)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
    
    // MARK: - 2. PANE: Gestione Schede
    private var tabsManagementPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            paneTitle("Gestione Schede", icon: "sidebar.left")
            
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Schede fissate ed Essentials")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Toggle("Ripristina le schede fissate all'URL iniziale alla chiusura", isOn: $state.restorePinnedTabsToPinnedUrl)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Divider().background(ZenTokens.borderColor).padding(.vertical, 2)
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Comportamento chiusura schede fissate (⌘ W)")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(ZenTokens.primaryText)
                        
                        Picker("Comportamento", selection: $state.pinnedCloseBehavior) {
                            ForEach(PinnedCloseBehavior.allCases) { b in
                                Text(b.label).tag(b)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(state.activeAccentColor)
                    }
                    
                    Divider().background(ZenTokens.borderColor).padding(.vertical, 2)
                    
                    Toggle("Separa gli Essentials per spazio di lavoro", isOn: $state.separateEssentials)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                }
            }
            
            cardContainer {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Schede e navigazione")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Toggle("Apri i link esterni / target=\"_blank\" in nuove schede", isOn: $state.openLinksInNewTab)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Toggle("Passa immediatamente alla nuova scheda quando apri un link", isOn: $state.switchToNewTabOnOpen)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Toggle("Alla chiusura di una scheda, seleziona quella usata più di recente", isOn: $state.selectRecentlyUsedOnClose)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                }
            }
            
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Spazi di Lavoro e Sidebar")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(ZenTokens.primaryText)
                    
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Larghezza Sidebar")
                                .font(.system(size: 13))
                                .foregroundColor(ZenTokens.primaryText)
                            Spacer()
                            Text("\(Int(state.sidebarWidth)) px")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(state.activeAccentColor)
                            if Int(state.sidebarWidth) != 211 {
                                Button("Reset 211") {
                                    state.sidebarWidth = 211
                                }
                                .font(.system(size: 11))
                                .foregroundColor(state.activeAccentColor)
                            }
                        }
                        Slider(value: $state.sidebarWidth, in: 180...520, step: 1)
                            .tint(state.activeAccentColor)
                    }
                    
                    Divider().background(ZenTokens.borderColor)
                    
                    Toggle("Mostra cartelle e gruppi schede (📁 Ai Suite)", isOn: $state.showTabFolders)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                }
            }
        }
    }
    
    // MARK: - 3. PANE: Tasti Scorciatoie
    private var shortcutsPane: some View {
        let groups: [(String, [(String, String)])] = [
            ("File", [
                ("⌘ T", "Nuova scheda"),
                ("⌘ W", "Chiudi scheda / Scarica scheda fissata (Unload)"),
                ("⇧ ⌘ T", "Riapri ultima scheda chiusa"),
                ("⌘ R", "Ricarica pagina")
            ]),
            ("Modifica", [
                ("⌘ L", "Barra indirizzi / Ricerca Zen"),
                ("⌘ F", "Trova nella pagina"),
                ("⌘ ,", "Impostazioni Zen")
            ]),
            ("Barra laterale", [
                ("⌘ S / ⌘ B", "Mostra/Nascondi barra laterale"),
                ("⇧ ⌘ D", "Fissa/Sfissa scheda attiva"),
                ("⇧ ⌘ K", "Chiudi tutte le schede non fissate")
            ]),
            ("Modalità Compatta", [
                ("⌘ S", "Attiva/disattiva modalità compatta"),
                ("⌥ ⌘ S", "Barra laterale fluttuante")
            ]),
            ("Dividi Vista", [
                ("⌥ ⌘ V", "Split View Verticale"),
                ("⌥ ⌘ H", "Split View Orizzontale"),
                ("⌥ ⌘ U", "Rimuovi divisione (Unsplit)")
            ]),
            ("Zoom", [
                ("⌘ +", "Aumenta zoom pagina"),
                ("⌘ -", "Riduci zoom pagina"),
                ("⌘ 0", "Ripristina zoom 100%")
            ]),
            ("Spazi e Navigazione", [
                ("⌃ 1..4", "Passa al Workspace 1..4"),
                ("⌘ 1..8", "Seleziona scheda 1..8"),
                ("⌘ 9", "Seleziona ultima scheda")
            ])
        ]
        
        return VStack(alignment: .leading, spacing: 14) {
            paneTitle("Tasti Scorciatoie", icon: "keyboard")
            
            ForEach(groups, id: \.0) { groupTitle, items in
                let isExpanded = expandedShortcutGroups.contains(groupTitle)
                cardContainer {
                    VStack(alignment: .leading, spacing: 10) {
                        Button(action: {
                            withAnimation(ZenTokens.quickAnimation) {
                                if isExpanded {
                                    expandedShortcutGroups.remove(groupTitle)
                                } else {
                                    expandedShortcutGroups.insert(groupTitle)
                                }
                            }
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(state.activeAccentColor)
                                Text(groupTitle)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(state.activeAccentColor)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        
                        if isExpanded {
                            VStack(spacing: 8) {
                                ForEach(items, id: \.1) { key, desc in
                                    shortcutRow(key: key, desc: desc)
                                }
                            }
                            .padding(.top, 2)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - 4. PANE: Zen Mod
    private var modsPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            paneTitle("Zen Mod", icon: "paintpalette.fill")
            
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Better Unloaded Tabs (scala di grigi e trasparenza sulle schede scaricate)", isOn: $state.betterUnloadedTabs)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Divider().background(ZenTokens.borderColor)
                    
                    Toggle("Angoli arrotondati (12px) sulle schede Web", isOn: $state.roundedWebCorners)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Divider().background(ZenTokens.borderColor)
                    
                    Toggle("Margini fluttuanti attorno alla pagina Web", isOn: $state.floatingCardPadding)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Divider().background(ZenTokens.borderColor)
                    
                    Toggle("Dark Boost su tutti i siti web", isOn: $state.forceDarkBoostAllSites)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                }
            }
        }
    }
    
    // MARK: - 5. PANE: Account e sincronizzazione
    private var syncPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            paneTitle("Account e sincronizzazione", icon: "person.crop.circle")
            
            cardContainer {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Stato Profilo Locale")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(ZenTokens.primaryText)
                    Text("Tutte le preferenze di ZenPad vengono salvate automaticamente in locale sul tuo iPad.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }
        }
    }
    
    // MARK: - 6. PANE: Ricerca
    private var searchPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            paneTitle("Ricerca", icon: "magnifyingglass")
            
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Motore di ricerca predefinito")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Picker("Motore di ricerca", selection: $state.defaultSearchEngine) {
                        Text("DuckDuckGo").tag("DuckDuckGo")
                        Text("Google").tag("Google")
                        Text("Ecosia").tag("Ecosia")
                        Text("Bing").tag("Bing")
                    }
                    .pickerStyle(.segmented)
                    
                    Divider().background(ZenTokens.borderColor).padding(.vertical, 4)
                    
                    Toggle("Mostra nome motore nella barra di ricerca", isOn: $state.searchSuggestionsEnabled)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                }
            }
        }
    }
    
    // MARK: - 7. PANE: Privacy
    private var privacyPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            paneTitle("Privacy e sicurezza", icon: "lock.shield.fill")
            
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Protezione antitracciamento")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(ZenTokens.primaryText)
                    
                    HStack(spacing: 12) {
                        Button(action: { state.trackingProtectionLevel = .standard }) {
                            layoutOptionCard(title: "Standard", subtitle: "Bilanciata", icon: "shield.lefthalf.filled", isSelected: state.trackingProtectionLevel == .standard)
                        }
                        .buttonStyle(.plain)
                        
                        Button(action: { state.trackingProtectionLevel = .strict }) {
                            layoutOptionCard(title: "Rigida", subtitle: "Blocco totale", icon: "shield.fill", isSelected: state.trackingProtectionLevel == .strict)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    Divider().background(ZenTokens.borderColor).padding(.vertical, 4)
                    
                    Button(action: {
                        state.clearWebsiteData {
                            dataClearedFeedback = true
                        }
                    }) {
                        HStack {
                            Image(systemName: "trash")
                            Text(dataClearedFeedback ? "Cookie e cache eliminati!" : "Cancella cookie, cache e dati dei siti web")
                                .font(.system(size: 13, weight: .medium))
                            Spacer()
                        }
                        .foregroundColor(dataClearedFeedback ? .green : .red)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
    
    // MARK: - 8. PANE: Avanzate
    private var advancedPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            paneTitle("Avanzate e prestazioni", icon: "slider.horizontal.3")
            
            cardContainer {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Navigazione & Prestazioni")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Toggle("Scorrimento fluido ProMotion (decelerazione naturale)", isOn: $state.smoothScrolling)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Toggle("Picture-in-Picture (PiP) per video WebKit", isOn: $state.allowPiP)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                    
                    Toggle("Feedback aptico su cambio scheda e controlli", isOn: $state.hapticFeedback)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .foregroundColor(ZenTokens.primaryText)
                }
            }
        }
    }
    
    // MARK: - 9. PANE: Informazioni
    private var aboutPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            paneTitle("Informazioni su Zen", icon: "info.circle.fill")
            
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 26))
                            .foregroundColor(state.activeAccentColor)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("ZenPad v1.0 per iPadOS")
                                .font(.title3.bold())
                                .foregroundColor(ZenTokens.primaryText)
                            Text("Basato sull'architettura e UI di Zen Browser Desktop")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Helper UI Components
    private func paneTitle(_ text: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(state.activeAccentColor)
            Text(text)
                .font(.title2.bold())
                .foregroundColor(ZenTokens.primaryText)
        }
        .padding(.bottom, 2)
    }
    
    private func cardContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ZenTokens.cardDark)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(ZenTokens.borderColor, lineWidth: 1)
        )
    }
    
    private func layoutOptionCard(title: String, subtitle: String, icon: String, isSelected: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(isSelected ? state.activeAccentColor : .secondary)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(ZenTokens.primaryText)
            Text(subtitle)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(isSelected ? ZenTokens.hoverBackground : ZenTokens.elevatedSurface.opacity(0.4))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(isSelected ? state.activeAccentColor : ZenTokens.subtleBorder, lineWidth: 1.5)
        )
    }
    
    private func shortcutRow(key: String, desc: String) -> some View {
        HStack {
            Text(desc)
                .font(.system(size: 13))
                .foregroundColor(ZenTokens.primaryText.opacity(0.88))
            Spacer()
            Text(key)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(state.activeAccentColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(ZenTokens.hoverBackground)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
    }
    
    #if canImport(UIKit)
    /// Estrae il colore dominante più vibrante da un'immagine (stile Matugen).
    private func extractDominantColor(from image: UIImage) -> UIColor? {
        let size = CGSize(width: 24, height: 24)
        UIGraphicsBeginImageContextWithOptions(size, true, 1)
        image.draw(in: CGRect(origin: .zero, size: size))
        let resized = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        guard let cgImage = resized?.cgImage,
              let data = cgImage.dataProvider?.data,
              let ptr = CFDataGetBytePtr(data) else { return nil }
        
        let bytesPerPixel = cgImage.bitsPerPixel / 8
        let totalPixels = cgImage.width * cgImage.height
        var bestScore: CGFloat = -1
        var bestColor: UIColor?
        
        for i in 0..<totalPixels {
            let offset = i * bytesPerPixel
            let r = CGFloat(ptr[offset]) / 255.0
            let g = CGFloat(ptr[offset + 1]) / 255.0
            let b = CGFloat(ptr[offset + 2]) / 255.0
            let color = UIColor(red: r, green: g, blue: b, alpha: 1.0)
            var h: CGFloat = 0, s: CGFloat = 0, br: CGFloat = 0, a: CGFloat = 0
            if color.getHue(&h, saturation: &s, brightness: &br, alpha: &a) {
                let score = s * (1.0 - abs(br - 0.6))
                if score > bestScore && br > 0.2 {
                    bestScore = score
                    bestColor = color
                }
            }
        }
        return bestColor
    }
    #endif
    
    // MARK: - 4B. PANE: Estensioni, uBlock AdBlock & Userscript
    private var extensionsPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            paneTitle("Estensioni e uBlock", icon: "puzzlepiece.extension.fill")
            
            // uBlock Origin WebKit Engine
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        HStack(spacing: 8) {
                            Image(systemName: "shield.checkered")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(adBlock.isEnabled ? .red : .secondary)
                            Text("uBlock Origin (Motore WebKit)")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(ZenTokens.primaryText)
                        }
                        Spacer()
                        Text("\(adBlock.compiledRuleCount) regole")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(state.activeAccentColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(ZenTokens.elevatedSurface)
                            .clipShape(Capsule())
                    }
                    
                    Text("Blocca pubblicità, banner, tracker e pubblicità video su YouTube direttamente tramite WKContentRuleListStore (liste uBlock Filters + EasyList + EasyPrivacy).")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    
                    Toggle("Attiva uBlock AdBlock", isOn: $adBlock.isEnabled)
                        .font(.system(size: 13))
                        .tint(state.activeAccentColor)
                        .onChange(of: adBlock.isEnabled) { _, _ in
                            state.reapplyExtensionsToAllWebViews(reloadActive: true)
                        }
                    
                    if adBlock.isEnabled {
                        Divider().background(ZenTokens.borderColor)
                        
                        Toggle("Blocca Tracker e Telemetria (EasyPrivacy)", isOn: $adBlock.blockTrackersAndAnalytics)
                            .font(.system(size: 13))
                            .tint(state.activeAccentColor)
                            .onChange(of: adBlock.blockTrackersAndAnalytics) { _, _ in
                                state.reapplyExtensionsToAllWebViews(reloadActive: true)
                            }
                        
                        Toggle("YouTube Ad-Skipper & Filtri Cosmetici", isOn: $adBlock.youtubeAdSkipEnabled)
                            .font(.system(size: 13))
                            .tint(state.activeAccentColor)
                            .onChange(of: adBlock.youtubeAdSkipEnabled) { _, _ in
                                state.reapplyExtensionsToAllWebViews(reloadActive: true)
                            }
                        
                        Divider().background(ZenTokens.borderColor)
                        
                        HStack(spacing: 8) {
                            TextField("Aggiungi dominio da bloccare (es. ads.example.com)", text: $newBlockedDomain)
                                .font(.system(size: 12.5))
                                .padding(.horizontal, 10)
                                .frame(height: 32)
                                .background(ZenTokens.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            
                            Button("Blocca") {
                                let clean = newBlockedDomain.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !clean.isEmpty else { return }
                                adBlock.customBlockedDomains.append(clean)
                                newBlockedDomain = ""
                                state.reapplyExtensionsToAllWebViews(reloadActive: true)
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.black.opacity(0.85))
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(state.activeAccentColor)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .buttonStyle(.plain)
                        }
                        
                        if !adBlock.disabledHosts.isEmpty {
                            Text("Siti in Whitelist (uBlock disattivato):")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.secondary)
                                .padding(.top, 4)
                            
                            ForEach(Array(adBlock.disabledHosts).sorted(), id: \.self) { host in
                                HStack {
                                    Text(host)
                                        .font(.system(size: 12))
                                    Spacer()
                                    Button("Riattiva") {
                                        adBlock.disabledHosts.remove(host)
                                        state.reapplyExtensionsToAllWebViews(reloadActive: true)
                                    }
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(state.activeAccentColor)
                                }
                            }
                        }
                    }
                }
            }
            
            // Userscripts (.user.js - stile Tampermonkey)
            cardContainer {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Userscript (.user.js)")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(ZenTokens.primaryText)
                        Spacer()
                        Button(action: {
                            dismiss()
                            state.createTab(url: URL(string: "https://greasyfork.org/it/scripts")!)
                        }) {
                            Label("Esplora Greasy Fork", systemImage: "globe")
                                .font(.system(size: 12, weight: .medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(state.activeAccentColor.opacity(0.20))
                                .foregroundColor(state.activeAccentColor)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        
                        Button(action: { isImportingUserscript = true }) {
                            Label("File", systemImage: "doc.badge.plus")
                                .font(.system(size: 12, weight: .medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(ZenTokens.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        
                        Button(action: { showNewScriptEditor.toggle() }) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .bold))
                                .frame(width: 28, height: 28)
                                .background(state.activeAccentColor.opacity(0.22))
                                .foregroundColor(state.activeAccentColor)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    
                    if showNewScriptEditor {
                        VStack(alignment: .leading, spacing: 8) {
                            TextField("Nome script (es. SponsorBlock)", text: $newScriptName)
                                .font(.system(size: 12.5))
                                .padding(8)
                                .background(ZenTokens.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            TextField("Dominio / @match (es. * oppure youtube.com)", text: $newScriptMatch)
                                .font(.system(size: 12.5))
                                .padding(8)
                                .background(ZenTokens.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            TextEditor(text: $newScriptBody)
                                .font(.system(size: 11.5, design: .monospaced))
                                .frame(height: 90)
                                .padding(4)
                                .background(ZenTokens.elevatedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            Button("Salva Userscript") {
                                let name = newScriptName.trimmingCharacters(in: .whitespacesAndNewlines)
                                let body = newScriptBody.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !body.isEmpty else { return }
                                let item = ZenUserscript(
                                    name: name.isEmpty ? "Script personalizzato" : name,
                                    matchPattern: newScriptMatch.isEmpty ? "*" : newScriptMatch,
                                    source: body
                                )
                                adBlock.userscripts.insert(item, at: 0)
                                newScriptName = ""
                                newScriptMatch = "*"
                                newScriptBody = ""
                                showNewScriptEditor = false
                                state.reapplyExtensionsToAllWebViews(reloadActive: true)
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.black.opacity(0.85))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(state.activeAccentColor)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 4)
                    }
                    
                    if adBlock.userscripts.isEmpty {
                        Text("Nessuno userscript installato. Tocca \"Esplora Greasy Fork\" per installarli con 1 tap, oppure importa da File.")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(adBlock.userscripts) { script in
                            HStack(spacing: 10) {
                                Toggle("", isOn: Binding(
                                    get: { script.isEnabled },
                                    set: { val in
                                        if let idx = adBlock.userscripts.firstIndex(where: { $0.id == script.id }) {
                                            adBlock.userscripts[idx].isEnabled = val
                                            state.reapplyExtensionsToAllWebViews(reloadActive: true)
                                        }
                                    }
                                ))
                                .labelsHidden()
                                .tint(state.activeAccentColor)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(script.name)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(ZenTokens.primaryText)
                                    Text(script.matchPattern)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Button(action: {
                                    adBlock.userscripts.removeAll { $0.id == script.id }
                                    state.reapplyExtensionsToAllWebViews(reloadActive: true)
                                }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12))
                                        .foregroundColor(.red.opacity(0.85))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    
                    Divider().background(ZenTokens.borderColor).padding(.vertical, 4)
                    
                    Text("Consigliati (1 tap)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                    
                    ForEach(ZenAdBlockEngine.recommendedUserscripts) { rec in
                        let isInstalled = adBlock.userscripts.contains(where: { $0.name == rec.name })
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(rec.name)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(ZenTokens.primaryText)
                                Text(rec.matchPattern == "*" ? "Tutti i siti" : rec.matchPattern)
                                    .font(.system(size: 10.5))
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button(isInstalled ? "Installato ✓" : "Installa") {
                                guard !isInstalled else { return }
                                adBlock.userscripts.insert(rec, at: 0)
                                state.reapplyExtensionsToAllWebViews(reloadActive: true)
                            }
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(isInstalled ? .secondary : .black.opacity(0.85))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(isInstalled ? ZenTokens.elevatedSurface : state.activeAccentColor)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .buttonStyle(.plain)
                            .disabled(isInstalled)
                        }
                    }
                }
            }
        }
    }
}
