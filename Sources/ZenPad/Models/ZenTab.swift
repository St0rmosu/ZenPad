import Foundation

public struct ZenTab: Identifiable, Hashable, Codable {
    public let id: UUID
    public var url: URL
    public var title: String
    public var isPinned: Bool
    public var isEssential: Bool
    public var initialPinnedURL: URL?
    public var isUnloaded: Bool
    public var workspaceId: UUID
    public var folderName: String?
    public var canGoBack: Bool
    public var canGoForward: Bool
    public var isLoading: Bool
    public var progress: Double
    public var lastAccessed: Date
    
    public init(
        id: UUID = UUID(),
        url: URL = URL(string: "https://duckduckgo.com")!,
        title: String = "Nuova scheda",
        isPinned: Bool = false,
        isEssential: Bool = false,
        initialPinnedURL: URL? = nil,
        isUnloaded: Bool = false,
        workspaceId: UUID,
        folderName: String? = nil,
        canGoBack: Bool = false,
        canGoForward: Bool = false,
        isLoading: Bool = false,
        progress: Double = 0.0,
        lastAccessed: Date = Date()
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.isPinned = isPinned
        self.isEssential = isEssential
        self.initialPinnedURL = initialPinnedURL ?? (isPinned ? url : nil)
        self.isUnloaded = isUnloaded
        self.workspaceId = workspaceId
        self.folderName = folderName
        self.canGoBack = canGoBack
        self.canGoForward = canGoForward
        self.isLoading = isLoading
        self.progress = progress
        self.lastAccessed = lastAccessed
    }
}
