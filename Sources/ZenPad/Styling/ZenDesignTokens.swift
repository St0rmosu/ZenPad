import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Design tokens extracted from Zen Browser config with full iPadOS Light/Dark & System Accent adaptation.
public struct ZenTokens {
    // MARK: - Geometry & Spacing (211px da xulstore.json)
    public static let sidebarCompactWidth: CGFloat = 56.0
    public static let sidebarExpandedWidth: CGFloat = 211.0
    public static let workspaceButtonSize: CGFloat = 32.0
    public static let elementSeparation: CGFloat = 8.0
    public static let webCardCornerRadius: CGFloat = 12.0
    public static let tabCornerRadius: CGFloat = 8.0
    public static let minTouchTarget: CGFloat = 40.0
    public static let splitterWidth: CGFloat = 4.0
    
    // MARK: - Matugen Default Accent Color (#dea136)
    public static let matugenGold = Color(red: 0xDE / 255.0, green: 0xA1 / 255.0, blue: 0x36 / 255.0)
    public static let accentColor = matugenGold
    
    // MARK: - Adaptive Light / Dark Colors (reagiscono a Sistema / Chiaro / Scuro di iPadOS)
    #if canImport(UIKit)
    public static let backgroundDark = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 16/255, green: 16/255, blue: 17/255, alpha: 1)
            : UIColor.systemGroupedBackground
    })
    
    public static let sidebarDark = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 22/255, green: 22/255, blue: 24/255, alpha: 1)
            : UIColor.secondarySystemGroupedBackground
    })
    
    public static let cardDark = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 30/255, green: 30/255, blue: 32/255, alpha: 1)
            : UIColor.systemBackground
    })
    
    public static let elevatedSurface = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 36/255, green: 36/255, blue: 39/255, alpha: 1)
            : UIColor.tertiarySystemFill
    })
    
    public static let hoverBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.08)
            : UIColor.black.withAlphaComponent(0.06)
    })
    
    public static let activeTabBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.12)
            : UIColor.black.withAlphaComponent(0.10)
    })
    
    public static let borderColor = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.10)
            : UIColor.black.withAlphaComponent(0.10)
    })
    
    public static let subtleBorder = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.06)
            : UIColor.black.withAlphaComponent(0.07)
    })
    
    public static let primaryText = Color.primary
    public static let secondaryText = Color.secondary
    #else
    public static let backgroundDark = Color(red: 16/255, green: 16/255, blue: 16/255)
    public static let sidebarDark = Color(red: 20/255, green: 20/255, blue: 21/255)
    public static let cardDark = Color(red: 26/255, green: 26/255, blue: 27/255)
    public static let elevatedSurface = Color(red: 34/255, green: 34/255, blue: 36/255)
    public static let hoverBackground = Color.white.opacity(0.08)
    public static let activeTabBackground = Color.white.opacity(0.12)
    public static let borderColor = Color.white.opacity(0.10)
    public static let subtleBorder = Color.white.opacity(0.06)
    public static let primaryText = Color.white
    public static let secondaryText = Color.secondary
    #endif
    
    public static let themedIconColor = matugenGold
    
    // MARK: - Animations
    public static let springAnimation = Animation.interpolatingSpring(mass: 1.0, stiffness: 300, damping: 25, initialVelocity: 0.5)
    public static let quickAnimation = Animation.easeInOut(duration: 0.15)
}
