import Foundation

final class PersistenceService: Sendable {
    private static let key = "com.hidethemapps.hiddenItems"

    func save(_ items: [MenuBarItem]) {
        let persistable = items.map(\.persisted)
        guard let data = try? JSONEncoder().encode(persistable) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }

    func load() -> [PersistedItem] {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let items = try? JSONDecoder().decode([PersistedItem].self, from: data)
        else { return [] }
        return items
    }
}
