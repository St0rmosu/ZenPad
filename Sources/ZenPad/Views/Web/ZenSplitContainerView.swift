import SwiftUI

public struct ZenSplitContainerView: View {
    @ObservedObject var state: ZenStateManager
    
    public init(state: ZenStateManager) {
        self.state = state
    }
    
    public var body: some View {
        GeometryReader { proxy in
            HStack(spacing: ZenTokens.elementSeparation) {
                if state.isSplitViewActive, let secTab = state.secondaryTab, let primTab = state.activeTab {
                    if state.splitOrientation == .vertical {
                        let totalWidth = proxy.size.width - ZenTokens.elementSeparation
                        let leftWidth = max(200, totalWidth * state.splitRatio)
                        let rightWidth = max(200, totalWidth * (1.0 - state.splitRatio))
                        
                        webCard(tab: primTab, isPrimary: true)
                            .frame(width: leftWidth)
                        
                        webCard(tab: secTab, isPrimary: false)
                            .frame(width: rightWidth)
                    } else {
                        VStack(spacing: ZenTokens.elementSeparation) {
                            webCard(tab: primTab, isPrimary: true)
                            webCard(tab: secTab, isPrimary: false)
                        }
                    }
                } else if let primTab = state.activeTab {
                    webCard(tab: primTab, isPrimary: true)
                } else {
                    emptyZenView
                }
            }
        }
    }
    
    // MARK: - The Zen Floating Web Card
    @ViewBuilder
    private func webCard(tab: ZenTab, isPrimary: Bool) -> some View {
        let radius: CGFloat = state.roundedWebCorners ? ZenTokens.webCardCornerRadius : 0
        
        ZStack(alignment: .top) {
            if tab.isUnloaded {
                ZenTokens.cardDark
            } else {
                #if canImport(UIKit)
                ZenWebView(tabId: tab.id, state: state)
                    .id(tab.id)
                    .background(ZenTokens.cardDark)
                #else
                ZenTokens.cardDark
                #endif
            }
            
            if tab.isLoading {
                GeometryReader { geom in
                    Rectangle()
                        .fill(state.activeAccentColor)
                        .frame(width: geom.size.width * CGFloat(tab.progress), height: 2.5)
                        .animation(.linear(duration: 0.2), value: tab.progress)
                }
                .frame(height: 2.5)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(isPrimary ? ZenTokens.borderColor : ZenTokens.subtleBorder, lineWidth: state.roundedWebCorners ? 1 : 0)
        )
        .shadow(color: Color.black.opacity(state.floatingCardPadding ? 0.28 : 0), radius: 10, x: 0, y: 4)
        .contentShape(Rectangle())
        .onTapGesture {
            if state.currentWorkspace.activeTabId != tab.id {
                state.selectTab(tab.id)
            }
        }
    }
    
    private var emptyZenView: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles")
                .font(.system(size: 48))
                .foregroundColor(state.activeAccentColor)
            Text("Zen Browser")
                .font(.title2.weight(.medium))
                .foregroundColor(ZenTokens.primaryText)
            Text("Nessuna scheda aperta")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZenTokens.cardDark)
        .clipShape(RoundedRectangle(cornerRadius: state.roundedWebCorners ? ZenTokens.webCardCornerRadius : 0, style: .continuous))
    }
}
