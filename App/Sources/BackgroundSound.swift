import AVFoundation
import AppKit

/// 0.42: background sounds for a focus plan — made by the app itself (no files, no internet):
/// white, pink and brown noise; waves (brown noise that swells and falls every 7–12 s); rain (soft pink noise with drops).
enum BackgroundSound {
    private static var engine: AVAudioEngine?
    private(set) static var playing: String?
    private static var volumeNow = 40
    /// The running plan's sound, so it comes back after a try in the plan window — and after a quit
    /// (kept in this Mac's settings "planSound", "id|volume").
    private static var planSound: (id: String, volume: Int)? {
        get {
            let p = (UserDefaults.standard.string(forKey: "planSound") ?? "").split(separator: "|")
            guard p.count == 2, let v = Int(p[1]) else { return nil }
            return (String(p[0]), v)
        }
        set { UserDefaults.standard.set(newValue.map { "\($0.id)|\($0.volume)" }, forKey: "planSound") }
    }

    /// 0.43: the plan's sound as kept on this Mac (id, volume), nil = none.
    static var keptSound: (id: String, volume: Int)? { planSound }
    /// 0.43: quiet during a break step — the plan keeps its sound and gets it back with `unhush`.
    private(set) static var hushed = false

    /// The running plan's sound (nil = the plan has none: silence). False = it could not start (no sound output).
    /// `quiet`: the plan starts in a break — remember the sound but stay silent.
    @discardableResult static func playForPlan(_ id: String?, volume: Int, quiet: Bool = false) -> Bool {
        hushed = false
        if let id {
            planSound = (id, volume)
            if quiet { hushed = true; stop(); return true }
            return play(id, volume: volume)
        }
        planSound = nil; stop(); return true
    }
    /// 0.43: a break step begins: silence, but the plan keeps its sound.
    static func hush() {
        guard planSound != nil, !hushed else { return }
        hushed = true
        stop()
    }
    /// 0.43: the break is over: the plan's sound comes back. False = it could not start.
    @discardableResult static func unhush() -> Bool {
        guard hushed else { return true }
        hushed = false
        return resumeForPlan()
    }
    /// After a quit: the plan still runs, so its sound comes back as it was.
    @discardableResult static func resumeForPlan() -> Bool {
        guard let p = planSound else { return true }
        return play(p.id, volume: p.volume)
    }
    /// Try a sound in the plan window; `endTry` brings back the plan's own sound (or silence).
    @discardableResult static func tryOut(_ id: String, volume: Int) -> Bool {
        if play(id, volume: volume) { return true }
        endTry()   // did not start: the plan's own sound comes back
        return false
    }
    /// Told when a sound stopped and could not start again (after a wake or another output).
    static var onLost: (() -> Void)?
    static func endTry() { if let p = planSound, !hushed { play(p.id, volume: p.volume) } else { stop() } }

    /// AirPods on or off, another output, or the Mac waking up stops the engine: start the same sound again.
    private static var watching = false
    private static func watch() {
        guard !watching else { return }
        watching = true
        func again() {
            guard let id = playing else { return }
            let v = volumeNow
            if play(id, volume: v) { return }
            // The output may need a moment (just woke, AirPods connecting): once more after 2 s, then say so.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                guard engine == nil, !hushed, planSound != nil || id == playing else { return }
                if !play(id, volume: v) { onLost?() }
            }
        }
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { n in
            if let e = n.object as? AVAudioEngine, e === engine { again() }   // only our engine that plays now
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in again() }
    }

    /// Plays sound `id` (from `TimerPlan.sounds`) at `volume` 5…100; a sound already playing is replaced.
    @discardableResult private static func play(_ id: String, volume: Int) -> Bool {
        stop()
        watch()
        guard !id.isEmpty else { return true }
        let e = AVAudioEngine()
        let rate = e.outputNode.outputFormat(forBus: 0).sampleRate > 0 ? e.outputNode.outputFormat(forBus: 0).sampleRate : 44_100
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2) else { return false }
        let maker = Maker(kind: id, rate: rate)
        let node = AVAudioSourceNode(format: format) { _, _, frames, list -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            for f in 0..<Int(frames) {
                let (l, r) = maker.next()
                if buffers.count > 0, let p = buffers[0].mData?.assumingMemoryBound(to: Float.self) { p[f] = l }
                if buffers.count > 1, let p = buffers[1].mData?.assumingMemoryBound(to: Float.self) { p[f] = r }
            }
            return noErr
        }
        e.attach(node)
        e.connect(node, to: e.mainMixerNode, format: format)
        e.mainMixerNode.outputVolume = Float(min(100, max(5, volume))) / 100 * 0.6   // never loud
        do { try e.start() } catch { return false }
        engine = e
        playing = id
        volumeNow = volume
        return true
    }

    private static func stop() {
        engine?.stop()
        engine = nil
        playing = nil
    }

    /// Makes the samples. Runs on the audio thread: no locks, no allocations.
    private final class Maker {
        let kind: String, rate: Double
        var b0: Float = 0, b1: Float = 0, b2: Float = 0, b3: Float = 0, b4: Float = 0, b5: Float = 0, b6: Float = 0   // pink filter
        var brownL: Float = 0, brownR: Float = 0
        var t: Double = 0, wavePeriod: Double = 9, waveStart: Double = 0
        var drop: Float = 0, dropPan: Float = 0.5, dropTone: Float = 0
        var seed: UInt32 = 22_222
        /// The sound as a number, decided once (no text compare per sample on the audio thread).
        let k: Int
        init(kind: String, rate: Double) {
            self.kind = kind; self.rate = rate
            k = ["white", "pink", "brown", "waves", "rain"].firstIndex(of: kind) ?? -1
        }

        @inline(__always) func white() -> Float {   // fast random −1…1
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(Int32(bitPattern: seed)) / Float(Int32.max)
        }
        @inline(__always) func pink() -> Float {   // Paul Kellet's pink filter
            let w = white()
            b0 = 0.99886 * b0 + w * 0.0555179; b1 = 0.99332 * b1 + w * 0.0750759
            b2 = 0.96900 * b2 + w * 0.1538520; b3 = 0.86650 * b3 + w * 0.3104856
            b4 = 0.55000 * b4 + w * 0.5329522; b5 = -0.7616 * b5 - w * 0.0168980
            let out = b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362
            b6 = w * 0.115926
            return out * 0.11
        }
        @inline(__always) func brown(_ v: inout Float) -> Float {
            v = (v + 0.02 * white()) / 1.02
            return v * 3.5
        }

        func next() -> (Float, Float) {
            t += 1 / rate
            switch k {
            case 0: let w = white() * 0.25; return (w, white() * 0.25)
            case 1: return (pink(), pink())
            case 2: return (brown(&brownL), brown(&brownR))
            case 3:
                // One swell: rises fast, falls slowly; each wave a little different in length.
                var phase = (t - waveStart) / wavePeriod
                if phase >= 1 { waveStart = t; wavePeriod = 7 + Double(abs(white())) * 5; phase = 0 }
                let swell = Float(phase < 0.3 ? sin(phase / 0.3 * .pi / 2) : 0.5 + 0.5 * cos((phase - 0.3) / 0.7 * .pi))
                let level = 0.15 + 0.85 * swell * swell
                let hiss = pink() * 0.35 * swell   // the foam at the top of a wave
                return ((brown(&brownL) * 0.8 + hiss) * level, (brown(&brownR) * 0.8 + hiss) * level)
            case 4:
                // A steady soft rain plus single drops that ring out quickly.
                if drop < 0.001, abs(white()) > 0.9993 { drop = 0.25 + abs(white()) * 0.35; dropPan = abs(white()); dropTone = 0 }
                var d: Float = 0
                if drop > 0.001 { dropTone += 1; d = drop * white() * 0.6; drop *= 0.996 }
                let bed = pink() * 0.55
                return (bed + d * (1 - dropPan), pink() * 0.55 + d * dropPan)
            default: return (0, 0)
            }
        }
    }
}
