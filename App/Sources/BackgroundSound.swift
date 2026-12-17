import AVFoundation

/// 0.42: background sounds for a focus plan — made by the app itself (no files, no internet):
/// white, pink and brown noise; waves (brown noise that swells and falls every 7–12 s); rain (soft pink noise with drops).
enum BackgroundSound {
    private static var engine: AVAudioEngine?
    private(set) static var playing: String?
    /// The running plan's sound, so it comes back after a try in the plan window.
    private static var planSound: (id: String, volume: Int)?

    /// The running plan's sound (nil = the plan has none: silence).
    static func playForPlan(_ id: String?, volume: Int) {
        if let id { planSound = (id, volume); play(id, volume: volume) } else { planSound = nil; stop() }
    }
    /// Try a sound in the plan window; `endTry` brings back the plan's own sound (or silence).
    static func tryOut(_ id: String, volume: Int) { play(id, volume: volume) }
    static func endTry() { if let p = planSound { play(p.id, volume: p.volume) } else { stop() } }

    /// Plays sound `id` (from `TimerPlan.sounds`) at `volume` 5…100; a sound already playing is replaced.
    private static func play(_ id: String, volume: Int) {
        stop()
        guard !id.isEmpty else { return }
        let e = AVAudioEngine()
        let rate = e.outputNode.outputFormat(forBus: 0).sampleRate > 0 ? e.outputNode.outputFormat(forBus: 0).sampleRate : 44_100
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2) else { return }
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
        do { try e.start() } catch { return }
        engine = e
        playing = id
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
        init(kind: String, rate: Double) { self.kind = kind; self.rate = rate }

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
            switch kind {
            case "white": let w = white() * 0.25; return (w, white() * 0.25)
            case "pink": return (pink(), pink())
            case "brown": return (brown(&brownL), brown(&brownR))
            case "waves":
                // One swell: rises fast, falls slowly; each wave a little different in length.
                var phase = (t - waveStart) / wavePeriod
                if phase >= 1 { waveStart = t; wavePeriod = 7 + Double(abs(white())) * 5; phase = 0 }
                let swell = Float(phase < 0.3 ? sin(phase / 0.3 * .pi / 2) : 0.5 + 0.5 * cos((phase - 0.3) / 0.7 * .pi))
                let level = 0.15 + 0.85 * swell * swell
                let hiss = pink() * 0.35 * swell   // the foam at the top of a wave
                return ((brown(&brownL) * 0.8 + hiss) * level, (brown(&brownR) * 0.8 + hiss) * level)
            case "rain":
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
