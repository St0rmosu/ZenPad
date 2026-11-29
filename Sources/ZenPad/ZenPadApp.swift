import SwiftUI
#if canImport(UIKit)
import UIKit

@MainActor
public final class ZenSceneDelegate: NSObject, UIWindowSceneDelegate {
    public func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let shortcutItem = connectionOptions.shortcutItem {
            ZenAppDelegate.handleShortcut(shortcutItem)
        }
    }
    
    public func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        let handled = ZenAppDelegate.handleShortcut(shortcutItem)
        completionHandler(handled)
    }
}

@MainActor
public final class ZenAppDelegate: NSObject, UIApplicationDelegate {
    public func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        ZenStateManager.shared.updateHomeScreenShortcuts()
        return true
    }
    
    public func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = ZenSceneDelegate.self
        return config
    }
    
    @discardableResult
    public static func handleShortcut(_ item: UIApplicationShortcutItem) -> Bool {
        let state = ZenStateManager.shared
        switch item.type {
        case "com.lollo.ZenPad.newTab":
            state.createTab()
            return true
        case "com.lollo.ZenPad.search":
            state.focusOmnibar()
            return true
        case "com.lollo.ZenPad.bookmarks":
            state.selectedStuffSection = .spaces
            state.isStuffPanelOpen = true
            return true
        case "com.lollo.ZenPad.openTab":
            if let idStr = item.userInfo?["tabId"] as? String, let uuid = UUID(uuidString: idStr) {
                state.selectTab(uuid)
            }
            return true
        case "com.lollo.ZenPad.openTabs":
            state.isStuffPanelOpen = false
            if state.isHardwareKeyboardActive {
                state.sidebarMode = (state.toolbarLayout == .collapsed) ? .compact : .expanded
            } else {
                state.isTouchDrawerOpen = true
            }
            return true
        default:
            return false
        }
    }
}
#endif

@main
public struct ZenPadApp: App {
    #if canImport(UIKit)
    @UIApplicationDelegateAdaptor(ZenAppDelegate.self) private var appDelegate
    #endif
    @StateObject private var state = ZenStateManager.shared
    
    public init() {}
    
    public var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(state.appearanceMode.colorScheme)
                .tint(state.tintOverride)
        }
        .commands {
            // MARK: - Schede & File
            CommandGroup(replacing: .newItem) {
                Button("Nuova scheda") {
                    state.createTab()
                }
                .keyboardShortcut("t", modifiers: .command)
                
                Button("Riapri scheda chiusa") {
                    state.reopenLastClosedTab()
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])
                
                Button("Chiudi scheda") {
                    state.closeActiveTab()
                }
                .keyboardShortcut("w", modifiers: .command)
                
                Button("Chiudi schede non fissate") {
                    state.closeAllUnpinnedTabs()
                }
                .keyboardShortcut("k", modifiers: [.command, .shift])
            }
            
            // MARK: - Navigazione & Cronologia
            CommandMenu("Navigazione") {
                Button("Indietro") {
                    state.goBack()
                }
                .keyboardShortcut("[", modifiers: .command)
                
                Button("Avanti") {
                    state.goForward()
                }
                .keyboardShortcut("]", modifiers: .command)
                
                Button("Ricarica pagina") {
                    state.reload()
                }
                .keyboardShortcut("r", modifiers: .command)
                
                Button("Barra degli indirizzi") {
                    state.focusOmnibar()
                }
                .keyboardShortcut("l", modifiers: .command)
                
                Divider()
                
                Button("Scheda successiva") {
                    state.nextTab()
                }
                .keyboardShortcut("]", modifiers: [.command, .shift])
                
                Button("Scheda precedente") {
                    state.previousTab()
                }
                .keyboardShortcut("[", modifiers: [.command, .shift])
            }
            
            // MARK: - Zen UI & Sidebar
            CommandMenu("Visualizza") {
                Button("Mostra/Nascondi Barra Laterale") {
                    state.toggleSidebar()
                }
                .keyboardShortcut("s", modifiers: .command)
                
                Button("Mostra Barra Laterale (Alt)") {
                    state.sidebarMode = .expanded
                }
                .keyboardShortcut("s", modifiers: [.command, .option])
                
                Button("Fissa / Sfissa Scheda") {
                    state.togglePinActiveTab()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            }
            
            // MARK: - Zen Split View
            CommandMenu("Split View") {
                Button("Dividi in Verticale") {
                    state.splitVertical()
                }
                .keyboardShortcut("v", modifiers: [.command, .option])
                
                Button("Dividi in Orizzontale") {
                    state.splitHorizontal()
                }
                .keyboardShortcut("h", modifiers: [.command, .option])
                
                Button("Rimuovi Divisione") {
                    state.unsplit()
                }
                .keyboardShortcut("u", modifiers: [.command, .option])
            }
            
            // MARK: - Workspaces (Adattati al formato macOS: Ctrl+1..4)
            CommandMenu("Spazi di lavoro") {
                Button("Passa a Personale") {
                    state.switchWorkspace(byIndex: 0)
                }
                .keyboardShortcut("1", modifiers: .control)
                
                Button("Passa a Lavoro") {
                    state.switchWorkspace(byIndex: 1)
                }
                .keyboardShortcut("2", modifiers: .control)
                
                Button("Passa a Studio") {
                    state.switchWorkspace(byIndex: 2)
                }
                .keyboardShortcut("3", modifiers: .control)
                
                Button("Passa a Svago") {
                    state.switchWorkspace(byIndex: 3)
                }
                .keyboardShortcut("4", modifiers: .control)
                
                Divider()
                
                Button("Workspace 1 (Cmd+Alt)") {
                    state.switchWorkspace(byIndex: 0)
                }
                .keyboardShortcut("1", modifiers: [.command, .option])
                
                Button("Workspace 2 (Cmd+Alt)") {
                    state.switchWorkspace(byIndex: 1)
                }
                .keyboardShortcut("2", modifiers: [.command, .option])
                
                Button("Workspace 3 (Cmd+Alt)") {
                    state.switchWorkspace(byIndex: 2)
                }
                .keyboardShortcut("3", modifiers: [.command, .option])
                
                Button("Workspace 4 (Cmd+Alt)") {
                    state.switchWorkspace(byIndex: 3)
                }
                .keyboardShortcut("4", modifiers: [.command, .option])
            }
        }
    }
}
