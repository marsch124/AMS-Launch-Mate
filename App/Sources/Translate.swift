import SwiftUI
import AppKit
import Translation
import LaunchCore

/// Translating in the bar (0.19): "sv thank you". Apple's own Translation, on this Mac; nothing is sent to a service of ours.
@MainActor
final class Translator: ObservableObject {
    enum State: Equatable { case done(String, from: String), same, missing(String), failed }
    struct Outcome: Equatable { let key: String; let state: State }

    /// The newest finished answer; a line shows only when its key is the one typed now.
    @Published private(set) var outcome: Outcome?
    private var wanted: String?
    private var task: Task<Void, Never>?
    private let host = TranslatorHost()

    /// The line for what is typed ([] when it is not a translation). Asks for the translation 0.3 s after the last key.
    func lines(for typed: String) -> [Candidate] {
        guard let ask = Translate.parse(typed) else { wanted = nil; task?.cancel(); return [] }
        let to = Translate.name(of: ask.target)
        if let o = outcome, o.key == ask.key {
            switch o.state {
            case .done(let text, let from):
                return [Candidate(id: "translate:done", kind: .answer, title: text, detail: "\(Translate.name(of: from)) → \(to)")]
            case .same:
                return [Candidate(id: "translate:same", kind: .answer, title: ask.text, detail: "Already \(to)")]
            case .missing(let code):
                return [Candidate(id: "translate:missing", kind: .answer,
                                  title: "\(Translate.name(of: code)) is not downloaded for translation — System Settings › General › Language & Region › Translation Languages")]
            case .failed:
                return [Candidate(id: "translate:failed", kind: .answer, title: "The Mac could not translate that", detail: "Try other words")]
            }
        }
        request(ask)
        return [Candidate(id: "translate:wait", kind: .answer, title: "Translating…", detail: "\(to)")]
    }

    private func request(_ ask: Translate.Ask) {
        guard wanted != ask.key else { return }
        wanted = ask.key
        task?.cancel()
        task = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled, let self else { return }
            let state = await self.run(ask)
            guard !Task.isCancelled, self.wanted == ask.key else { return }
            self.outcome = Outcome(key: ask.key, state: state)
        }
    }

    private func run(_ ask: Translate.Ask) async -> State {
        guard let from = Translate.detect(ask.text) else { return .failed }
        if from == ask.target { return .same }
        let src = Locale.Language(identifier: from), dst = Locale.Language(identifier: ask.target)
        let availability = LanguageAvailability()
        // Each language that is not English must be installed (translation goes through English).
        for code in [ask.target, from] where code != "en" {
            if await availability.status(from: Locale.Language(identifier: code), to: Locale.Language(identifier: "en")) == .supported { return .missing(code) }
        }
        switch await availability.status(from: src, to: dst) {
        case .installed: break
        case .supported: return .missing(ask.target)
        default: return .failed
        }
        do {
            let text: String
            if #available(macOS 26.0, *) {
                text = try await TranslationSession(installedSource: src, target: dst).translate(ask.text).targetText
            } else {
                text = try await host.translate(ask.text, from: src, to: dst)
            }
            return .done(text, from: from)
        } catch { return .failed }
    }
}

/// macOS 15: Apple only hands out a session to a view's `.translationTask`; a tiny hidden window carries that view.
@MainActor
final class TranslatorHost {
    final class Box: ObservableObject {
        @Published var config: TranslationSession.Configuration?
        var text = ""
        var done: ((Result<String, Error>) -> Void)?
    }
    private let box = Box()
    private var window: NSWindow?

    func translate(_ text: String, from: Locale.Language, to: Locale.Language) async throws -> String {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: -200, y: -200, width: 1, height: 1), styleMask: .borderless, backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false; w.alphaValue = 0; w.ignoresMouseEvents = true; w.level = .normal
            w.contentView = NSHostingView(rootView: HostView(box: box))
            w.orderFrontRegardless()
            window = w
        }
        return try await withCheckedThrowingContinuation { cont in
            box.done?(.failure(CancellationError()))   // an older request still waiting ends here, never in the newer one
            box.text = text
            box.done = { cont.resume(with: $0) }
            if var c = box.config, c.source == from, c.target == to { c.invalidate(); box.config = c }
            else { box.config = TranslationSession.Configuration(source: from, target: to) }
        }
    }

    private struct HostView: View {
        @ObservedObject var box: Box
        var body: some View {
            Color.clear.frame(width: 1, height: 1)
                .translationTask(box.config) { session in
                    let done = box.done; box.done = nil
                    do { let r = try await session.translate(box.text); done?(.success(r.targetText)) }
                    catch { done?(.failure(error)) }
                }
        }
    }
}
