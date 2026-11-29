import SwiftUI

public struct ZenWorkspace: Identifiable, Hashable, Codable {
    public let id: UUID
    public var name: String
    public var iconEmoji: String
    public var iconSystemName: String
    public var accentColor: Color
    public var tabIds: [UUID]
    public var activeTabId: UUID?
    
    enum CodingKeys: String, CodingKey {
        case id, name, iconEmoji, iconSystemName, tabIds, activeTabId
    }
    
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(UUID.self, forKey: .id)
        self.name = try c.decode(String.self, forKey: .name)
        self.iconEmoji = try c.decode(String.self, forKey: .iconEmoji)
        self.iconSystemName = try c.decode(String.self, forKey: .iconSystemName)
        self.tabIds = try c.decode([UUID].self, forKey: .tabIds)
        self.activeTabId = try c.decodeIfPresent(UUID.self, forKey: .activeTabId)
        self.accentColor = ZenTokens.matugenGold
    }
    
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(iconEmoji, forKey: .iconEmoji)
        try c.encode(iconSystemName, forKey: .iconSystemName)
        try c.encode(tabIds, forKey: .tabIds)
        try c.encodeIfPresent(activeTabId, forKey: .activeTabId)
    }
    
    public init(
        id: UUID = UUID(),
        name: String,
        iconEmoji: String = "🌱",
        iconSystemName: String = "sparkles",
        accentColor: Color = ZenTokens.matugenGold,
        tabIds: [UUID] = [],
        activeTabId: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.iconEmoji = iconEmoji
        self.iconSystemName = iconSystemName
        self.accentColor = accentColor
        self.tabIds = tabIds
        self.activeTabId = activeTabId
    }
}
