import SwiftUI
import AppKit
import LaunchCore

/// Keeps the user's things in step between their Macs: one file in a folder of Documents that iCloud carries.
/// This Mac's own copy (Application Support) stays the place the app reads at start and writes at every change;
/// the shared file is joined with it record by record (`SharedFile`, `Library.merged`).
@MainActor
final class CloudSync: ObservableObject {
    enum State: Equatable {
        /// A test copy without a shared folder.
        case off
        /// Not looked yet.
        case starting
        /// No shared file yet and this Mac has nothing of its own to write.
        case looking
        /// A file is known, but iCloud has not brought its content to this Mac.
        case waiting
        case damaged
        /// A newer version of the app wrote the file.
        case newer
        /// The folder cannot be made or reached (the Mac guards Documents).
        case noFolder
        case ready
    }

    /// Inside the home folder. Documents is in iCloud Drive on the owner's Macs.
    nonisolated static let place = "Documents/03 Home/02 IT/01 SW/AMS Launch Mate"

    nonisolated static var folder: URL? {
        if AppModel.testFolder != nil {
            return ProcessInfo.processInfo.environment["AMS_LAUNCH_SHARED"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(place, isDirectory: true)
    }

    @Published private(set) var state: State = .starting
    @Published private(set) var lastWritten: Date?
    @Published private(set) var lastLooked: Date?
    /// The folder is carried by iCloud (false: the file is kept, but does not travel).
    @Published private(set) var inCloud = true
    @Published private(set) var problem: String?
    @Published private(set) var busy = false

    let folder: URL?
    private weak var model: AppModel?
    private let queue = DispatchQueue(label: "com.schabbauer.AMSLaunchMate.cloud", qos: .utility)
    private var watcher: FolderWatcher?
    private var pending: DispatchWorkItem?
    private var again: DispatchWorkItem?
    private var running = false
    private var wantsAnother = false

    init(model: AppModel) {
        self.model = model
        folder = CloudSync.folder
        if folder == nil { state = .off }
    }

    func start() {
        guard folder != nil else { return }
        sync()
    }

    /// The user's things changed: write them to the shared file a moment later.
    func changed() {
        guard folder != nil else { return }
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.sync() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    /// Settings › iCloud › Sync now.
    func syncNow() { sync() }

    /// The shared file cannot be read and the user chose to go on with this Mac's copy.
    func useThisMac() { sync(overDamaged: true) }

    private func watch(_ folder: URL) {
        guard watcher == nil else { return }
        let w = FolderWatcher(folder: folder) { [weak self] in
            Task { @MainActor in self?.changed() }
        }
        NSFileCoordinator.addFilePresenter(w)
        watcher = w
    }

    private func look(againIn seconds: Double) {
        again?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.sync() }
        again = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func sync(overDamaged: Bool = false) {
        guard let folder, let model else { return }
        if running { wantsAnother = true; return }
        running = true
        busy = true
        let mine = model.library
        let park = model.store.copies
        let watcher = self.watcher
        queue.async {
            let fm = FileManager.default
            var outcome = SharedFile.Outcome.failed("")
            var reachable = true
            do { try fm.createDirectory(at: folder, withIntermediateDirectories: true) } catch { reachable = false }
            let shared = SharedFile(folder: folder)
            var joined = mine
            if reachable {
                // What iCloud set aside when two Macs wrote in the same moment is joined in, then cleared.
                for version in NSFileVersion.unresolvedConflictVersionsOfItem(at: shared.url) ?? [] {
                    guard let raw = try? Data(contentsOf: version.url) else { continue }
                    if case .read(let other) = SharedFile.read(raw) { joined = Library.merged(base: joined, with: other) }
                    version.isResolved = true
                    try? version.remove()
                }
                var err: NSError?
                NSFileCoordinator(filePresenter: watcher).coordinate(writingItemAt: shared.url, options: .forMerging, error: &err) { _ in
                    outcome = shared.write(joined, overDamaged: overDamaged, park: park)
                }
                if let err { outcome = .failed(err.localizedDescription) }
            }
            let carried = (try? folder.resourceValues(forKeys: [.isUbiquitousItemKey]))?.isUbiquitousItem ?? false
            Task { @MainActor in
                self.finish(outcome, reachable: reachable, carried: carried || AppModel.isDemo, folder: folder)
            }
        }
    }

    private func finish(_ outcome: SharedFile.Outcome, reachable: Bool, carried: Bool, folder: URL) {
        running = false
        busy = false
        lastLooked = Date()
        inCloud = carried
        problem = nil
        again?.cancel()
        guard reachable else {
            state = .noFolder
            look(againIn: 30)
            return
        }
        watch(folder)
        switch outcome {
        case .written(let lib):
            state = .ready
            lastWritten = Date()
            adopt(lib)
        case .same(let lib):
            state = .ready
            if lastWritten == nil {
                lastWritten = (try? SharedFile(folder: folder).url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            }
            adopt(lib)
        case .waiting:
            if state != .ready { state = .waiting }
            look(againIn: 5)
        case .nothingToShare:
            state = .looking
            look(againIn: 10)
        case .damaged:
            state = .damaged
        case .newer:
            state = .newer
        case .failed(let why):
            problem = why.isEmpty ? nil : why
            look(againIn: 30)
        }
        if state == .ready { look(againIn: 300) }   // a quiet look now and then, should a change go unnoticed
        if wantsAnother { wantsAnother = false; sync() }
    }

    /// Takes what the shared file now holds. What the user changed while the file was being written stays.
    private func adopt(_ lib: Library) {
        guard let model else { return }
        let now = Library.merged(base: lib, with: model.library)
        let unsent = (try? now.encoded()) != (try? lib.encoded())
        model.adopt(now)
        if unsent { changed() }
    }

    // MARK: What the page and the menu say

    var line: (text: String, symbol: String, colour: Color) {
        let amber = Palette.colour(named: "amber")
        switch state {
        case .off: return ("This test copy shares nothing", "icloud.slash", .secondary)
        case .starting: return ("Looking…", "clock", amber)
        case .looking: return ("Looking for your things in iCloud — this Mac has none of its own yet", "clock", amber)
        case .waiting: return ("Waiting for iCloud to bring the file to this Mac", "clock", amber)
        case .damaged: return ("The shared file cannot be read. This Mac goes on with its own copy and writes nothing to iCloud.",
                               "exclamationmark.triangle.fill", .red)
        case .newer: return ("A newer AMS Launch Mate wrote the shared file. Install it on this Mac too; until then this Mac writes nothing to iCloud.",
                             "exclamationmark.triangle.fill", amber)
        case .noFolder: return ("The folder cannot be reached — allow Documents for AMS Launch Mate in System Settings › Privacy & Security › Files and Folders",
                                "exclamationmark.triangle.fill", amber)
        case .ready:
            if !inCloud { return ("Documents is not in iCloud on this Mac — the file is kept here but does not travel", "exclamationmark.triangle.fill", amber) }
            return ("In step with iCloud", "checkmark.circle.fill", .green)
        }
    }
}

/// Hears when something in the shared folder changes (iCloud brought a newer file).
final class FolderWatcher: NSObject, NSFilePresenter {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    private let onChange: () -> Void

    init(folder: URL, onChange: @escaping () -> Void) {
        presentedItemURL = folder
        self.onChange = onChange
        presentedItemOperationQueue.maxConcurrentOperationCount = 1
    }

    func presentedSubitemDidChange(at url: URL) {
        if url.lastPathComponent == SharedFile.name { onChange() }
    }
    func presentedItemDidChange() { onChange() }
    func presentedSubitemDidAppear(at url: URL) {
        if url.lastPathComponent == SharedFile.name { onChange() }
    }
}

// MARK: - Settings › iCloud

struct CloudPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject var cloud: CloudSync
    @State private var asking = false

    private static let shared = ["Snippets and their groups", "Links", "Short names for apps", "Web searches",
                                 "The apps where snippets stay off", "What you removed (the Removed page)"]
    private static let local = ["What you pick often", "The look of the bar", "The snippet picker's key",
                                "The permissions", "The dated safety copies (30 days)"]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("iCloud", systemImage: "icloud").font(.title3.bold()).foregroundStyle(Palette.cloud)
                Spacer()
                Button { cloud.syncNow() } label: { Label("Sync now", systemImage: "arrow.triangle.2.circlepath") }
                    .buttonStyle(.borderedProminent).tint(Palette.cloud)
                    .disabled(cloud.state == .off || cloud.busy)
                    .accessibilityIdentifier("cloudSyncNow")
            }

            let line = cloud.line
            VStack(alignment: .leading, spacing: 2) {
                Label(line.text, systemImage: line.symbol).foregroundStyle(line.colour)
                    .accessibilityIdentifier("cloudStatus")
                if cloud.state == .ready, let at = cloud.lastWritten {
                    Text("Last written \(at.formatted(date: .abbreviated, time: .shortened))")
                        .font(.callout).foregroundStyle(.secondary).padding(.leading, 26)
                }
                if let problem = cloud.problem {
                    Text(problem).font(.callout).foregroundStyle(.secondary).padding(.leading, 26)
                }
            }
            if cloud.state == .damaged {
                Button { asking = true } label: { Label("Use this Mac's copy", systemImage: "arrow.up.doc") }
                    .buttonStyle(.borderedProminent).tint(Palette.cloud)
                    .confirmationDialog("Write this Mac's things into the shared file?", isPresented: $asking) {
                        Button("Use this Mac's copy") { cloud.useThisMac() }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("The file that cannot be read is kept first, under Safety copies. Your other Mac then gets what this Mac has.")
                    }
            }

            GroupBox {
                HStack(spacing: 8) {
                    Image(systemName: "folder").foregroundStyle(Palette.cloud)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("The shared file").font(.callout).foregroundStyle(.secondary)
                        Text(shownPlace).textSelection(.enabled).lineLimit(2)
                    }
                    Spacer()
                    Button { showInFinder() } label: { Label("Show in Finder", systemImage: "magnifyingglass") }
                        .disabled(cloud.folder == nil)
                }
                .padding(2)
            }

            HStack(alignment: .top, spacing: 10) {
                list("Shared between your Macs", symbol: "icloud", items: Self.shared)
                list("Stays on this Mac", symbol: "desktopcomputer", items: Self.local)
            }
            Text("A second Mac with AMS Launch Mate gets the same things by itself. The newer change of a snippet wins; nothing is deleted.")
                .font(.callout).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(12)
    }

    private var shownPlace: String {
        "~/" + CloudSync.place + "/" + SharedFile.name
    }

    private func list(_ title: String, symbol: String, items: [String]) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 3) {
                Label(title, systemImage: symbol).font(.headline).foregroundStyle(Palette.cloud)
                ForEach(items, id: \.self) { Text("· " + $0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(2)
        }
    }

    private func showInFinder() {
        guard let folder = cloud.folder else { return }
        let file = folder.appendingPathComponent(SharedFile.name)
        if FileManager.default.fileExists(atPath: file.path) { NSWorkspace.shared.activateFileViewerSelecting([file]) }
        else { NSWorkspace.shared.open(folder) }
    }
}
