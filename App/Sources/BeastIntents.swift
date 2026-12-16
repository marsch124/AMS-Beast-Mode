import AppIntents
import Foundation
import BeastCore

/// 0.7: start a list by voice or button — Siri, the Shortcuts app, Spotlight and the iPhone's Action button.
/// The intent opens the app and starts the list the same way a tapped "Tap to start" reminder does.

/// One of the owner's lists, as Siri and Shortcuts see it.
struct ListEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "List"
    static var defaultQuery = ListQuery()

    var id: UUID
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(id: UUID, name: String) { self.id = id; self.name = name }
    init(_ list: BeastList) {
        id = list.id
        name = list.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "List" : list.name
    }
}

struct ListQuery: EntityQuery {
    init() {}

    @MainActor func entities(for identifiers: [UUID]) async throws -> [ListEntity] {
        let lists = await IntentDoor.lists()
        return identifiers.compactMap { id in lists.first { $0.id == id }.map(ListEntity.init) }
    }

    @MainActor func suggestedEntities() async throws -> [ListEntity] {
        await IntentDoor.lists().map(ListEntity.init)
    }
}

enum BeastIntentError: Error, CustomLocalizedStringResourceConvertible {
    case gone
    var localizedStringResource: LocalizedStringResource {
        switch self { case .gone: return "That list is not there any more." }
    }
}

struct StartListIntent: AppIntent {
    static var title: LocalizedStringResource = "Start a list"
    static var description = IntentDescription("Opens Beast Mode and starts one of your lists.")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "List") var list: ListEntity

    init() {}
    init(list: ListEntity) { self.list = list }

    @MainActor func perform() async throws -> some IntentResult {
        guard await IntentDoor.lists().contains(where: { $0.id == list.id }) else { throw BeastIntentError.gone }
        IntentDoor.start(list.id)
        return .result()
    }
}

struct BeastShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartListIntent(), phrases: [
            "Start \(\.$list) in \(.applicationName)",
            "Start my \(\.$list) list in \(.applicationName)",
            "\(.applicationName) start \(\.$list)",
        ], shortTitle: "Start a list", systemImageName: "flame.fill")
    }
}

/// Hands a "start this list" from Siri or Shortcuts to the screens — at once when they are up, else as soon as
/// the first screen appears (the app may just have been opened for it). Starts it exactly once.
@MainActor
enum IntentDoor {
    private static var ready = false
    private static var waiting: UUID?

    /// The first screen is up (BeastModeApp calls this when the window appears).
    static func screenIsReady() {
        ready = true
        guard let id = waiting else { return }
        waiting = nil
        DispatchQueue.main.async { NotificationCenter.default.post(name: .beastStartList, object: id) }
    }

    static func start(_ id: UUID) {
        if ready { NotificationCenter.default.post(name: .beastStartList, object: id) } else { waiting = id }
    }

    /// The live lists. Right after a cold start the store may not be set yet: wait up to 3 seconds for it.
    static func lists() async -> [BeastList] {
        for _ in 0..<30 {
            // Still looking for the shared file and nothing on this device yet: give iCloud a moment.
            if let store = AppHandles.store, !(store.lists.isEmpty && store.fileState != .ready) { return store.lists }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        return AppHandles.store?.lists ?? []
    }
}
