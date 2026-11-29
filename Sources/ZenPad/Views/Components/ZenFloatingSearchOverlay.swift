import SwiftUI

/// Replicates Zen Desktop's Floating URL/Command Search Bar (Image 2)
public struct ZenFloatingSearchOverlay: View {
    @ObservedObject var state: ZenStateManager
    @Binding var isPresented: Bool
    @State private var query: String = ""
    @FocusState private var isFocused: Bool
    
    public init(state: ZenStateManager, isPresented: Binding<Bool>) {
        self.state = state
        self._isPresented = isPresented
    }
    
    private var matchingOpenTabs: [ZenTab] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let tabs = state.currentTabs.filter { $0.url.absoluteString != "about:blank" }
        if q.isEmpty {
            return Array(tabs.prefix(4))
        }
        return tabs.filter {
            $0.title.localizedCaseInsensitiveContains(q) ||
            $0.url.absoluteString.localizedCaseInsensitiveContains(q)
        }.prefix(4).map { $0 }
    }
    
    private var matchingHistory: [ZenHistoryEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let openURLs = Set(matchingOpenTabs.map { $0.url.absoluteString })
        var seenHosts = Set<String>()
        let deduped = state.browsingHistory.filter { entry in
            guard !openURLs.contains(entry.url.absoluteString) else { return false }
            let key = q.isEmpty ? (entry.url.host ?? entry.url.absoluteString) : entry.url.absoluteString
            return seenHosts.insert(key).inserted
        }
        if q.isEmpty {
            return Array(deduped.prefix(4))
        }
        return deduped.filter {
            $0.title.localizedCaseInsensitiveContains(q) ||
            $0.url.absoluteString.localizedCaseInsensitiveContains(q)
        }.prefix(4).map { $0 }
    }
    
    private var matchingActions: [(title: String, icon: String, action: () -> Void)] {
        let all: [(String, String, () -> Void)] = [
            ("Nuova scheda", "plus.square", { state.createTab() }),
            ("Impostazioni Zen", "gearshape", { state.isSettingsOpen = true }),
            ("Dividi in Split View Verticale", "rectangle.split.2x1", { state.splitVertical() }),
            ("Attiva/Disattiva Dark Boost su tutti i siti", "moon.stars.fill", { state.forceDarkBoostAllSites.toggle() }),
            ("Pulisci schede non fissate", "trash", { state.closeAllUnpinnedTabs() }),
            ("Apri pannello Library / Stuff", "tray.full", { state.toggleStuffPanel() })
        ]
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        return all.filter { $0.0.localizedCaseInsensitiveContains(q) }
    }
    
    public var body: some View {
        ZStack {
            // Dimmed backdrop
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture {
                    dismissOverlay()
                }
            
            VStack(spacing: 0) {
                if !state.isHardwareKeyboardActive {
                    Spacer().frame(height: 44)
                }
                
                VStack(spacing: 0) {
                    // Top Search Input
                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(state.activeAccentColor)
                        
                        ZenVirtualKeyboardTextField(
                            text: $query,
                            placeholder: "Cerca con \(state.defaultSearchEngine) o inserisci un URL...",
                            onSubmit: {
                                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !trimmed.isEmpty {
                                    state.navigateActiveTab(to: trimmed)
                                }
                                dismissOverlay()
                            }
                        )
                        .frame(height: 38)
                        
                        if !query.isEmpty {
                            Button(action: { query = "" }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 16))
                                    .foregroundColor(.secondary)
                                    .frame(width: 28, height: 28)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            
                            Button(action: {
                                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !trimmed.isEmpty {
                                    state.navigateActiveTab(to: trimmed)
                                }
                                dismissOverlay()
                            }) {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.black.opacity(0.85))
                                    .frame(width: 32, height: 32)
                                    .background(Circle().fill(state.activeAccentColor))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                
                let openTabs = matchingOpenTabs
                let history = matchingHistory
                let actions = matchingActions
                
                if !openTabs.isEmpty || !history.isEmpty || !actions.isEmpty || !query.isEmpty {
                    Divider()
                        .background(ZenTokens.borderColor)
                    
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 2) {
                            // Direct search / URL action when typing
                            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                Button(action: {
                                    state.navigateActiveTab(to: query)
                                    dismissOverlay()
                                }) {
                                    HStack(spacing: 10) {
                                        Image(systemName: "magnifyingglass")
                                            .font(.system(size: 13))
                                            .foregroundColor(state.activeAccentColor)
                                            .frame(width: 20)
                                        Text("Cerca \"\(query)\" con \(state.defaultSearchEngine)")
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundColor(ZenTokens.primaryText)
                                            .lineLimit(1)
                                        Spacer()
                                        Text("Invio ↵")
                                            .font(.system(size: 11))
                                            .foregroundColor(.secondary)
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 9)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                            
                            // Open Tabs ("Passa alla scheda →")
                            ForEach(openTabs) { tab in
                                Button(action: {
                                    state.selectTab(tab.id)
                                    dismissOverlay()
                                }) {
                                    HStack(spacing: 10) {
                                        ZenFaviconView(url: tab.url, size: 16)
                                            .frame(width: 20)
                                        Text(tab.title.isEmpty ? (tab.url.host ?? "Scheda") : tab.title)
                                            .font(.system(size: 13))
                                            .foregroundColor(ZenTokens.primaryText)
                                            .lineLimit(1)
                                        Spacer()
                                        HStack(spacing: 4) {
                                            Text("Passa alla scheda")
                                                .font(.system(size: 11))
                                                .foregroundColor(ZenTokens.secondaryText)
                                            Image(systemName: "arrow.right")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundColor(ZenTokens.primaryText)
                                                .padding(4)
                                                .background(ZenTokens.elevatedSurface)
                                                .clipShape(RoundedRectangle(cornerRadius: 4))
                                        }
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                            
                            // History Results
                            ForEach(history) { entry in
                                Button(action: {
                                    state.navigateActiveTab(to: entry.url.absoluteString)
                                    dismissOverlay()
                                }) {
                                    HStack(spacing: 10) {
                                        ZenFaviconView(url: entry.url, size: 16)
                                            .frame(width: 20)
                                        Text(entry.title)
                                            .font(.system(size: 13))
                                            .foregroundColor(ZenTokens.primaryText)
                                            .lineLimit(1)
                                        Text("— \(entry.url.host ?? entry.url.absoluteString)")
                                            .font(.system(size: 12))
                                            .foregroundColor(ZenTokens.secondaryText)
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                            
                            // Zen Quick Commands
                            ForEach(Array(actions.enumerated()), id: \.offset) { _, item in
                                Button(action: {
                                    item.action()
                                    dismissOverlay()
                                }) {
                                    HStack(spacing: 10) {
                                        Image(systemName: item.icon)
                                            .font(.system(size: 13))
                                            .foregroundColor(state.activeAccentColor)
                                            .frame(width: 20)
                                        Text(item.title)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundColor(ZenTokens.primaryText)
                                        Spacer()
                                        Text("Azione Zen")
                                            .font(.system(size: 11))
                                            .foregroundColor(state.activeAccentColor)
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .frame(maxHeight: 280)
                }
            }
            .frame(maxWidth: 580)
            .background(ZenTokens.cardDark.opacity(0.98))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(state.activeAccentColor.opacity(0.40), lineWidth: 1.2)
            )
            .shadow(color: Color.black.opacity(0.50), radius: 28, x: 0, y: 14)
            .padding(.horizontal, 24)
            
            if !state.isHardwareKeyboardActive {
                Spacer(minLength: 0)
            }
            }
        }
        .onAppear {
            if let active = state.activeTab, active.url.absoluteString != "about:blank" {
                query = ""
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isFocused = true
            }
        }
    }
    
    private func dismissOverlay() {
        withAnimation(ZenTokens.quickAnimation) {
            isPresented = false
            state.isOmnibarFocused = false
        }
    }
}

#if canImport(UIKit)
import UIKit

private struct ZenVirtualKeyboardTextField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let onSubmit: () -> Void
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func makeUIView(context: Context) -> UITextField {
        let tf = UITextField()
        tf.delegate = context.coordinator
        tf.font = UIFont.systemFont(ofSize: 15)
        tf.textColor = UIColor.label
        tf.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.secondaryLabel.withAlphaComponent(0.7)]
        )
        tf.keyboardType = .webSearch
        tf.returnKeyType = .go
        tf.autocapitalizationType = .none
        tf.autocorrectionType = .no
        tf.spellCheckingType = .no
        tf.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            tf.becomeFirstResponder()
        }
        return tf
    }
    
    func updateUIView(_ uiView: UITextField, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
        uiView.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.secondaryLabel.withAlphaComponent(0.7)]
        )
    }
    
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: ZenVirtualKeyboardTextField
        init(_ parent: ZenVirtualKeyboardTextField) { self.parent = parent }
        
        @objc func textChanged(_ sender: UITextField) {
            parent.text = sender.text ?? ""
        }
        
        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            parent.onSubmit()
            return true
        }
    }
}
#endif
