import Cocoa
import Foundation

struct PetSettings {
    var serverURL: String
    var modelName: String
    var apiToken: String
    var windowOpacity: CGFloat
    var showOnAllSpaces: Bool
    var speechEnabled: Bool
    var petTheme: String
    var apiProvider: String

    static var current: PetSettings {
        PetSettings(
            serverURL: UserDefaults.standard.string(forKey: "serverURL") ?? "http://localhost:1234/v1",
            modelName: UserDefaults.standard.string(forKey: "modelName") ?? "google/gemma-4-31b",
            apiToken: UserDefaults.standard.string(forKey: "apiToken") ?? "",
            windowOpacity: CGFloat(UserDefaults.standard.object(forKey: "windowOpacity") as? Double ?? 1),
            showOnAllSpaces: UserDefaults.standard.object(forKey: "showOnAllSpaces") as? Bool ?? true,
            speechEnabled: UserDefaults.standard.object(forKey: "speechEnabled") as? Bool ?? false,
            petTheme: UserDefaults.standard.string(forKey: "petTheme") ?? "mint",
            apiProvider: UserDefaults.standard.string(forKey: "apiProvider") ?? "lmstudio"
        )
    }

    static var windowOpacity: CGFloat {
        current.windowOpacity
    }

    static var showOnAllSpaces: Bool {
        current.showOnAllSpaces
    }

    func save() {
        UserDefaults.standard.set(serverURL, forKey: "serverURL")
        UserDefaults.standard.set(modelName, forKey: "modelName")
        UserDefaults.standard.set(apiToken, forKey: "apiToken")
        UserDefaults.standard.set(Double(windowOpacity), forKey: "windowOpacity")
        UserDefaults.standard.set(showOnAllSpaces, forKey: "showOnAllSpaces")
        UserDefaults.standard.set(speechEnabled, forKey: "speechEnabled")
        UserDefaults.standard.set(petTheme, forKey: "petTheme")
        UserDefaults.standard.set(apiProvider, forKey: "apiProvider")
    }
}

struct HistoryRecord: Codable {
    let date: Date
    let mode: String
    let question: String
    let answer: String
}

enum HistoryStore {
    private static let key = "historyRecords"

    static func load() -> [HistoryRecord] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let records = try? JSONDecoder().decode([HistoryRecord].self, from: data) else {
            return []
        }
        return records
    }

    static func add(_ record: HistoryRecord) {
        var records = load()
        records.insert(record, at: 0)
        if records.count > 50 {
            records.removeLast(records.count - 50)
        }
        save(records)
    }

    static func clear() {
        save([])
    }

    private static func save(_ records: [HistoryRecord]) {
        guard let data = try? JSONEncoder().encode(records) else {
            return
        }
        UserDefaults.standard.set(data, forKey: key)
    }
}

