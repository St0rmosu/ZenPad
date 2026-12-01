import SwiftUI

#if canImport(UIKit)
import UIKit

// MARK: - Native iPadOS UIKeyCommand Controller
public struct ZenKeyCommandInstaller: UIViewControllerRepresentable {
    public let state: ZenStateManager
    
    public init(state: ZenStateManager) {
        self.state = state
    }
    
    public func makeUIViewController(context: Context) -> ZenCommandController {
        let vc = ZenCommandController()
        vc.state = state
        return vc
    }
    
    public func updateUIViewController(_ uiViewController: ZenCommandController, context: Context) {
        uiViewController.state = state
    }
    
    public class ZenCommandController: UIViewController, UIGestureRecognizerDelegate {
        var state: ZenStateManager?
        
        override public var canBecomeFirstResponder: Bool { true }
        
        override public func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            becomeFirstResponder()
            installInputDetectorsIfNeeded()
        }
        
        private var detectorsInstalled = false
        private func installInputDetectorsIfNeeded() {
            guard !detectorsInstalled, let targetView = view.window ?? view.superview ?? view else { return }
            detectorsInstalled = true
            
            // Finger touch detector (.direct) -> Touch UI
            let fingerTap = UITapGestureRecognizer(target: self, action: #selector(handleDirectTouch))
            fingerTap.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
            fingerTap.cancelsTouchesInView = false
            fingerTap.delaysTouchesBegan = false
            fingerTap.delaysTouchesEnded = false
            fingerTap.delegate = self
            targetView.addGestureRecognizer(fingerTap)
            
            // Trackpad/Mouse detector (.indirectPointer) -> Desktop/Keyboard UI
            let pointerTap = UITapGestureRecognizer(target: self, action: #selector(handlePointerInput))
            pointerTap.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
            pointerTap.cancelsTouchesInView = false
            pointerTap.delaysTouchesBegan = false
            pointerTap.delaysTouchesEnded = false
            pointerTap.delegate = self
            targetView.addGestureRecognizer(pointerTap)
            // Trackpad/Mouse hover detector -> activates Desktop/Trackpad mode as soon as cursor moves!
            let pointerHover = UIHoverGestureRecognizer(target: self, action: #selector(handlePointerHover(_:)))
            targetView.addGestureRecognizer(pointerHover)
        }
        
        public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }
        
        @objc private func handleDirectTouch() {
            state?.setHardwareKeyboardActive(false)
        }
        
        @objc private func handlePointerInput() {
            state?.setHardwareKeyboardActive(true)
        }
        
        @objc private func handlePointerHover(_ gr: UIHoverGestureRecognizer) {
            if gr.state == .began || gr.state == .changed {
                state?.setHardwareKeyboardActive(true)
            }
        }
        
        override public var keyCommands: [UIKeyCommand]? {
            var list: [UIKeyCommand] = []
            
            // Standard Navigation & Tabs (macOS keys)
            list.append(UIKeyCommand(title: "Nuova scheda", action: #selector(actNewTab), input: "t", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Chiudi scheda", action: #selector(actCloseTab), input: "w", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Riapri scheda chiusa", action: #selector(actReopenTab), input: "t", modifierFlags: [.command, .shift]))
            list.append(UIKeyCommand(title: "Ricarica pagina", action: #selector(actReload), input: "r", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Indietro", action: #selector(actBack), input: "[", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Avanti", action: #selector(actFwd), input: "]", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Indietro", action: #selector(actBack), input: UIKeyCommand.inputLeftArrow, modifierFlags: .command))
            list.append(UIKeyCommand(title: "Avanti", action: #selector(actFwd), input: UIKeyCommand.inputRightArrow, modifierFlags: .command))
            list.append(UIKeyCommand(title: "Barra indirizzi", action: #selector(actOmnibar), input: "l", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Copia URL corrente", action: #selector(actCopyURL), input: "c", modifierFlags: [.command, .shift]))
            list.append(UIKeyCommand(title: "Trova nella pagina", action: #selector(actFind), input: "f", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Aumenta zoom", action: #selector(actZoomIn), input: "+", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Aumenta zoom (=)", action: #selector(actZoomIn), input: "=", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Riduci zoom", action: #selector(actZoomOut), input: "-", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Ripristina zoom", action: #selector(actZoomReset), input: "0", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Impostazioni...", action: #selector(actSettings), input: ",", modifierFlags: .command))
            
            // Zen UI & Sidebar
            list.append(UIKeyCommand(title: "Barra laterale", action: #selector(actToggleSidebar), input: "s", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Barra laterale (macOS)", action: #selector(actToggleSidebar), input: "b", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Split View Verticale", action: #selector(actSplitV), input: "v", modifierFlags: [.command, .alternate]))
            list.append(UIKeyCommand(title: "Split View Orizzontale", action: #selector(actSplitH), input: "h", modifierFlags: [.command, .alternate]))
            list.append(UIKeyCommand(title: "Rimuovi Divisione", action: #selector(actUnsplit), input: "u", modifierFlags: [.command, .alternate]))
            list.append(UIKeyCommand(title: "Fissa/Sfissa scheda", action: #selector(actPin), input: "d", modifierFlags: [.command, .shift]))
            list.append(UIKeyCommand(title: "Chiudi schede non fissate", action: #selector(actCloseUnpinned), input: "k", modifierFlags: [.command, .shift]))
            
            // Workspaces (macOS nativo: Ctrl + 1..4 e Cmd + Alt + 1..4)
            for i in 1...4 {
                list.append(UIKeyCommand(title: "Workspace \(i)", action: #selector(actWorkspaceCtrl(_:)), input: "\(i)", modifierFlags: .control))
                list.append(UIKeyCommand(title: "Workspace \(i) (Alt)", action: #selector(actWorkspaceAlt(_:)), input: "\(i)", modifierFlags: [.command, .alternate]))
            }
            list.append(UIKeyCommand(title: "Prossimo Workspace", action: #selector(actNextWs), input: UIKeyCommand.inputRightArrow, modifierFlags: [.command, .alternate]))
            list.append(UIKeyCommand(title: "Workspace Precedente", action: #selector(actPrevWs), input: UIKeyCommand.inputLeftArrow, modifierFlags: [.command, .alternate]))
            
            // Tab switching by index
            for i in 1...8 {
                list.append(UIKeyCommand(action: #selector(actTabNum(_:)), input: "\(i)", modifierFlags: .command))
            }
            list.append(UIKeyCommand(action: #selector(actTabLast), input: "9", modifierFlags: .command))
            list.append(UIKeyCommand(title: "Prossima Scheda", action: #selector(actNextTab), input: "]", modifierFlags: [.command, .shift]))
            list.append(UIKeyCommand(title: "Scheda Precedente", action: #selector(actPrevTab), input: "[", modifierFlags: [.command, .shift]))
            list.append(UIKeyCommand(title: "Prossima Scheda (Tab)", action: #selector(actNextTab), input: "\t", modifierFlags: .control))
            list.append(UIKeyCommand(title: "Scheda Precedente (Tab)", action: #selector(actPrevTab), input: "\t", modifierFlags: [.control, .shift]))
            list.append(UIKeyCommand(title: "Chiudi Glance", action: #selector(actEscape), input: UIKeyCommand.inputEscape, modifierFlags: []))
            
            return list
        }
        
        @objc func actNewTab() { state?.setHardwareKeyboardActive(true); state?.createTab() }
        @objc func actCloseTab() { state?.setHardwareKeyboardActive(true); state?.closeActiveTab() }
        @objc func actReopenTab() { state?.setHardwareKeyboardActive(true); state?.reopenLastClosedTab() }
        @objc func actReload() { state?.setHardwareKeyboardActive(true); state?.reload() }
        @objc func actBack() { state?.setHardwareKeyboardActive(true); state?.goBack() }
        @objc func actFwd() { state?.setHardwareKeyboardActive(true); state?.goForward() }
        @objc func actOmnibar() { state?.setHardwareKeyboardActive(true); state?.focusOmnibar() }
        @objc func actCopyURL() { state?.setHardwareKeyboardActive(true); state?.copyActiveURL() }
        @objc func actFind() {
            state?.setHardwareKeyboardActive(true)
            guard let state else { return }
            withAnimation(ZenTokens.quickAnimation) {
                state.isFindBarOpen.toggle()
            }
        }
        @objc func actZoomIn() { state?.setHardwareKeyboardActive(true); state?.zoomIn() }
        @objc func actZoomOut() { state?.setHardwareKeyboardActive(true); state?.zoomOut() }
        @objc func actZoomReset() { state?.setHardwareKeyboardActive(true); state?.resetZoom() }
        @objc func actSettings() { state?.setHardwareKeyboardActive(true); state?.isSettingsOpen = true }
        @objc func actToggleSidebar() { state?.setHardwareKeyboardActive(true); state?.toggleSidebar() }
        @objc func actSplitV() { state?.splitVertical() }
        @objc func actSplitH() { state?.splitHorizontal() }
        @objc func actUnsplit() { state?.unsplit() }
        @objc func actPin() { state?.togglePinActiveTab() }
        @objc func actCloseUnpinned() { state?.closeAllUnpinnedTabs() }
        @objc func actNextWs() { state?.nextWorkspace() }
        @objc func actPrevWs() { state?.previousWorkspace() }
        @objc func actNextTab() { state?.nextTab() }
        @objc func actPrevTab() { state?.setHardwareKeyboardActive(true); state?.previousTab() }
        @objc func actTabLast() { state?.setHardwareKeyboardActive(true); state?.selectLastTab() }
        @objc func actEscape() {
            if state?.glanceURL != nil {
                state?.closeGlance()
            } else if state?.isFindBarOpen == true {
                state?.clearFindInPage()
            }
        }
        
        @objc func actWorkspaceCtrl(_ cmd: UIKeyCommand) {
            if let inp = cmd.input, let n = Int(inp) { state?.switchWorkspace(byIndex: n - 1) }
        }
        @objc func actWorkspaceAlt(_ cmd: UIKeyCommand) {
            if let inp = cmd.input, let n = Int(inp) { state?.switchWorkspace(byIndex: n - 1) }
        }
        @objc func actTabNum(_ cmd: UIKeyCommand) {
            if let inp = cmd.input, let n = Int(inp) { state?.selectTabByIndex(n - 1) }
        }
    }
}
#endif

// MARK: - SwiftUI ViewModifier
public struct ZenCommandsModifier: ViewModifier {
    @ObservedObject var state: ZenStateManager
    
    public func body(content: Content) -> some View {
        ZStack {
            content
            
            #if canImport(UIKit)
            ZenKeyCommandInstaller(state: state)
                .frame(width: 0, height: 0)
                .opacity(0)
            #endif
        }
    }
}

public extension View {
    func zenCommands(state: ZenStateManager) -> some View {
        self.modifier(ZenCommandsModifier(state: state))
    }
}
