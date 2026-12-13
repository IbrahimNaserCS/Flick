import SwiftUI

@MainActor final class SettingsViewModel: ObservableObject {
    private let defaults: UserDefaults
    @Published var folders: [String] {
        didSet { defaults.set(folders, forKey: "folders") }
    }
    @Published var sort: SortOrder {
        didSet { defaults.set(sort.rawValue, forKey: "sort") }
    }
    @Published var sound: Bool {
        didSet { defaults.set(sound, forKey: "sound") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        folders = defaults.stringArray(forKey: "folders") ?? []
        sort = SortOrder(rawValue: defaults.integer(forKey: "sort")) ?? .oldest
        sound = defaults.bool(forKey: "sound")
    }
}
