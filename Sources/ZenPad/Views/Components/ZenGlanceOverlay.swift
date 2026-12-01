import SwiftUI
import WebKit

/// Zen Browser's Glance ("Sguardo") floating interactive preview modal (1:1 with Zen Desktop)
public struct ZenGlanceOverlay: View {
    @ObservedObject var state: ZenStateManager
    public let url: URL
    @State private var currentURL: URL
    @State private var isLoading: Bool = true
    
    public init(state: ZenStateManager, url: URL) {
        self.state = state
        self.url = url
        self._currentURL = State(initialValue: url)
    }
    
    public var body: some View {
        let accent = state.activeAccentColor
        
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture {
                    state.closeGlance()
                }
            
            HStack(alignment: .top, spacing: 10) {
                // Full-bleed rounded WebView card (no top header bar, 1:1 with Zen Desktop)
                ZStack(alignment: .top) {
                    #if canImport(UIKit)
                    ZenGlanceWebView(
                        initialURL: url,
                        appearanceMode: state.appearanceMode,
                        currentURL: $currentURL,
                        isLoading: $isLoading
                    )
                    #endif
                    
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.linear)
                            .tint(accent)
                    }
                }
                .frame(maxWidth: 920, maxHeight: .infinity)
                .background(ZenTokens.cardDark)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.55), radius: 28, y: 12)
                
                // 4 Floating Circular Action Buttons on top-right outside the Glance card
                VStack(spacing: 10) {
                    glanceCircleButton(icon: "xmark", tint: .black.opacity(0.85), bg: Color.white.opacity(0.90)) {
                        state.closeGlance()
                    }
                    glanceCircleButton(icon: "arrow.up.left.and.arrow.down.right", tint: .black.opacity(0.85), bg: Color.white.opacity(0.90)) {
                        state.promoteGlanceToTab(url: currentURL)
                    }
                    glanceCircleButton(icon: "rectangle.split.2x1", tint: .black.opacity(0.85), bg: Color.white.opacity(0.90)) {
                        state.promoteGlanceToSplit(url: currentURL)
                    }
                    glanceCircleButton(icon: "square.and.arrow.up", tint: .black.opacity(0.85), bg: Color.white.opacity(0.90)) {
                        state.shareURL(currentURL)
                    }
                }
                .padding(.top, 14)
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 22)
        }
    }
    
    private func glanceCircleButton(icon: String, tint: Color, bg: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 34, height: 34)
                .background(bg)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }
}

#if canImport(UIKit)
import UIKit

private struct ZenGlanceWebView: UIViewRepresentable {
    let initialURL: URL
    let appearanceMode: ZenAppearanceMode
    @Binding var currentURL: URL
    @Binding var isLoading: Bool
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let wv = WKWebView(frame: .zero, configuration: config)
        wv.navigationDelegate = context.coordinator
        wv.allowsBackForwardNavigationGestures = true
        wv.overrideUserInterfaceStyle = appearanceMode.uiInterfaceStyle
        ZenAdBlockEngine.shared.apply(to: wv, pageURL: initialURL)
        wv.load(URLRequest(url: initialURL))
        return wv
    }
    
    func updateUIView(_ uiView: WKWebView, context: Context) {}
    
    final class Coordinator: NSObject, WKNavigationDelegate {
        var parent: ZenGlanceWebView
        init(_ parent: ZenGlanceWebView) { self.parent = parent }
        
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async { self.parent.isLoading = true }
        }
        
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                if let url = webView.url { self.parent.currentURL = url }
            }
        }
    }
}
#endif
