import SwiftUI

/// Replicates Zen Desktop's Unified URL-Bar Site Controls & Extensions Popover
public struct ZenSiteControlsPopover: View {
    @ObservedObject var state: ZenStateManager
    @ObservedObject private var adBlock = ZenAdBlockEngine.shared
    public var onDismiss: (() -> Void)?
    
    public init(state: ZenStateManager, onDismiss: (() -> Void)? = nil) {
        self.state = state
        self.onDismiss = onDismiss
    }
    
    public var body: some View {
        let accent = state.activeAccentColor
        let currentHost = state.activeTab?.url.host
        let ublockActive = adBlock.isAdBlockActive(for: currentHost)
        let isPinned = state.activeTab?.isPinned ?? false
        
        VStack(alignment: .leading, spacing: 12) {
            // Top 4 Quick Actions: Bookmark, Boost, Screenshot, Share
            HStack(spacing: 8) {
                actionTile(
                    icon: isPinned ? "bookmark.fill" : "bookmark",
                    isActive: isPinned,
                    accent: accent
                ) {
                    state.togglePinActiveTab()
                }
                
                actionTile(
                    icon: "paintbrush.pointed.fill",
                    isActive: state.forceDarkBoostAllSites,
                    accent: accent
                ) {
                    state.forceDarkBoostAllSites.toggle()
                }
                
                actionTile(
                    icon: "camera",
                    isActive: false,
                    accent: accent
                ) {
                    onDismiss?()
                    state.isSiteControlsOpen = false
                    state.takeActiveWebViewScreenshot()
                }
                
                actionTile(
                    icon: "square.and.arrow.up",
                    isActive: false,
                    accent: accent
                ) {
                    onDismiss?()
                    state.isSiteControlsOpen = false
                    state.shareActiveURL()
                }
            }
            
            Divider()
                .background(ZenTokens.borderColor)
            
            Text("Estensioni")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(ZenTokens.primaryText)
            
            let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
            LazyVGrid(columns: cols, spacing: 8) {
                // uBlock Origin tile
                Button(action: {
                    if let host = currentHost {
                        adBlock.toggleHost(host)
                    } else {
                        adBlock.isEnabled.toggle()
                    }
                    state.reapplyExtensionsToAllWebViews(reloadActive: true)
                }) {
                    VStack(spacing: 4) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(ublockActive ? Color(red: 128/255, green: 20/255, blue: 20/255).opacity(0.32) : ZenTokens.elevatedSurface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(ublockActive ? Color(red: 195/255, green: 34/255, blue: 34/255).opacity(0.85) : ZenTokens.subtleBorder, lineWidth: 1)
                                )
                            UBlockShieldIcon(isActive: ublockActive)
                                .frame(width: 22, height: 22)
                        }
                        .frame(height: 38)
                        
                        Text("uBlock")
                            .font(.system(size: 10))
                            .foregroundColor(ZenTokens.secondaryText)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
                
                // Installed Userscripts
                ForEach(adBlock.userscripts.prefix(6)) { script in
                    Button(action: {
                        if let idx = adBlock.userscripts.firstIndex(where: { $0.id == script.id }) {
                            adBlock.userscripts[idx].isEnabled.toggle()
                            state.reapplyExtensionsToAllWebViews(reloadActive: true)
                        }
                    }) {
                        VStack(spacing: 4) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(script.isEnabled ? accent.opacity(0.22) : ZenTokens.elevatedSurface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(script.isEnabled ? accent.opacity(0.8) : ZenTokens.subtleBorder, lineWidth: 1)
                                    )
                                Image(systemName: "scroll.fill")
                                    .font(.system(size: 14))
                                    .foregroundColor(script.isEnabled ? accent : ZenTokens.secondaryText)
                                    .overlay(
                                        Group {
                                            if let iconStr = script.iconURL, let iconURL = URL(string: iconStr) {
                                                AsyncImage(url: iconURL) { img in
                                                    img.resizable().aspectRatio(contentMode: .fit)
                                                } placeholder: {
                                                    Color.clear
                                                }
                                                .frame(width: 22, height: 22)
                                                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                            }
                                        }
                                    )
                            }
                            .frame(height: 38)
                            
                            Text(script.name)
                                .font(.system(size: 10))
                                .foregroundColor(ZenTokens.secondaryText)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
                
                // "+" Manage / Import Extensions
                Button(action: {
                    onDismiss?()
                    state.isSiteControlsOpen = false
                    state.isSettingsOpen = true
                }) {
                    VStack(spacing: 4) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(ZenTokens.elevatedSurface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(ZenTokens.subtleBorder, lineWidth: 1)
                                )
                            Image(systemName: "plus")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(ZenTokens.primaryText)
                        }
                        .frame(height: 38)
                        
                        Text("Aggiungi")
                            .font(.system(size: 10))
                            .foregroundColor(ZenTokens.secondaryText)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(width: 256)
        .background(ZenTokens.sidebarDark)
    }
    
    private func actionTile(icon: String, isActive: Bool, accent: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(isActive ? accent : ZenTokens.primaryText)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(isActive ? accent.opacity(0.20) : ZenTokens.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(isActive ? accent.opacity(0.75) : ZenTokens.subtleBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

/// Real uBlock Origin hexagonal shield vector icon
private struct UBlockShieldIcon: View {
    let isActive: Bool
    
    var body: some View {
        ZStack {
            Canvas { context, size in
                let w = size.width
                let h = size.height
                var shield = Path()
                shield.move(to: CGPoint(x: w * 0.50, y: h * 0.04))
                shield.addLine(to: CGPoint(x: w * 0.92, y: h * 0.22))
                shield.addLine(to: CGPoint(x: w * 0.88, y: h * 0.62))
                shield.addQuadCurve(to: CGPoint(x: w * 0.50, y: h * 0.96), control: CGPoint(x: w * 0.78, y: h * 0.85))
                shield.addQuadCurve(to: CGPoint(x: w * 0.12, y: h * 0.62), control: CGPoint(x: w * 0.22, y: h * 0.85))
                shield.addLine(to: CGPoint(x: w * 0.08, y: h * 0.22))
                shield.closeSubpath()
                
                let fill = isActive ? Color(red: 185/255, green: 28/255, blue: 28/255) : Color(white: 0.42)
                context.fill(shield, with: .color(fill))
                context.stroke(shield, with: .color(.white.opacity(0.25)), lineWidth: 0.8)
            }
            
            Text("uO")
                .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .offset(y: -0.5)
        }
    }
}
