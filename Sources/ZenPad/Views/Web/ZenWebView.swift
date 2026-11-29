import SwiftUI
import WebKit

#if canImport(UIKit)
import UIKit

public struct ZenWebView: UIViewRepresentable {
    public let tabId: UUID
    public let state: ZenStateManager
    
    public init(tabId: UUID, state: ZenStateManager) {
        self.tabId = tabId
        self.state = state
    }
    
    public func makeUIView(context: Context) -> WKWebView {
        return state.getOrCreateWebView(for: tabId)
    }
    
    public func updateUIView(_ uiView: WKWebView, context: Context) {
        // WebView manages its own content through state methods
    }
}
#endif
