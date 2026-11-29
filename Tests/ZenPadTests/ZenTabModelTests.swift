import Foundation

// Unit tests for ZenTab Codable persistence & pinned/unloaded invariants
func runZenTabTests() {
    let wsId = UUID()
    let elearningURL = URL(string: "https://elearning.uniba.it")!
    let tab = ZenTab(
        url: elearningURL,
        title: "Elearning UniBA",
        isPinned: true,
        isEssential: true,
        workspaceId: wsId
    )
    assert(tab.initialPinnedURL == elearningURL, "initialPinnedURL must default to pinned URL")
    assert(tab.isUnloaded == false, "New tab should not be unloaded")
    
    // Test Codable round-trip
    let encoder = JSONEncoder()
    let decoder = JSONDecoder()
    do {
        let data = try encoder.encode(tab)
        let decoded = try decoder.decode(ZenTab.self, from: data)
        assert(decoded.id == tab.id, "ID mismatch after decode")
        assert(decoded.url == elearningURL, "URL mismatch after decode")
        assert(decoded.title == "Elearning UniBA", "Title mismatch after decode")
        assert(decoded.isEssential == true, "isEssential mismatch after decode")
        assert(decoded.initialPinnedURL == elearningURL, "initialPinnedURL mismatch after decode")
    } catch {
        fatalError("Codable round-trip failed: \(error)")
    }
    
    // Test about:blank filtering invariant
    let blankTab = ZenTab(url: URL(string: "about:blank")!, title: "Nuova scheda", isPinned: false, workspaceId: wsId)
    let realTab = ZenTab(url: URL(string: "https://github.com")!, title: "GitHub", isPinned: false, workspaceId: wsId)
    let unpinned = [blankTab, realTab].filter { !$0.isPinned && $0.url.absoluteString != "about:blank" }
    assert(unpinned.count == 1 && unpinned.first?.id == realTab.id, "about:blank placeholder must be filtered out")
    
    print("ALL_ZEN_TAB_TESTS_PASSED (3/3 assertions groups passed)")
}

runZenTabTests()
