import AVFoundation
import Foundation

/// Zero-asset procedural ambient weather synthesizer (rain, coastal gale, snow hush, foghorn, glass chime).
final class AmbientAudioEngine {
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private let eqNode = AVAudioUnitEQ(numberOfBands: 1)

    private var isRunning = false
    private var currentWeather: WeatherKind = .rain

    // Pink noise filter state + transient Easter-egg tone state
    private var b0: Float = 0
    private var b1: Float = 0
    private var b2: Float = 0
    private var targetNoiseGain: Float = 0.0
    private var smoothNoiseGain: Float = 0.0

    private var tonePhase: Float = 0
    private var toneFreq: Float = 587.33
    private var toneGain: Float = 0
    private var toneDecay: Float = 0.9997

    func setEnabled(_ enabled: Bool, weather: WeatherKind) {
        currentWeather = weather
        if enabled {
            startIfNeeded()
            applyWeatherFilter(weather)
            targetNoiseGain = gainFor(weather)
        } else {
            targetNoiseGain = 0.0
        }
    }

    func updateWeather(_ weather: WeatherKind, isEnabled: Bool) {
        currentWeather = weather
        guard isEnabled else { return }
        applyWeatherFilter(weather)
        targetNoiseGain = gainFor(weather)
    }

    func playEasterEggSound(for worldID: DioramaWorldID, isEnabled: Bool) {
        guard isEnabled else { return }
        startIfNeeded()
        switch worldID {
        case .peggysCove:
            toneFreq = 116.54 // Deep distant lighthouse foghorn
            toneGain = 0.22
            toneDecay = 0.99993
        case .tokyo:
            toneFreq = 659.25
            toneGain = 0.14
            toneDecay = 0.99982
        case .london:
            toneFreq = 329.63 // Warm Big Ben Westminster chime
            toneGain = 0.16
            toneDecay = 0.99988
        case .arabia:
            toneFreq = 440.00 // Warm Arabian resonant chime
            toneGain = 0.15
            toneDecay = 0.99986
        case .newYork:
            toneFreq = 587.33
            toneGain = 0.14
            toneDecay = 0.99982
        case .zermatt:
            toneFreq = 523.25
            toneGain = 0.14
            toneDecay = 0.99982
        case .kyoto:
            toneFreq = 783.99
            toneGain = 0.14
            toneDecay = 0.99985
        }
    }

    private func gainFor(_ weather: WeatherKind) -> Float {
        switch weather {
        case .clear: return 0.04
        case .snow: return 0.07
        case .rain: return 0.16
        case .gale: return 0.24
        }
    }

    private func applyWeatherFilter(_ weather: WeatherKind) {
        guard let band = eqNode.bands.first else { return }
        band.bypass = false
        switch weather {
        case .rain:
            band.filterType = .bandPass
            band.frequency = 1350
            band.bandwidth = 1.6
        case .gale:
            band.filterType = .lowPass
            band.frequency = 480
            band.bandwidth = 0.8
        case .snow:
            band.filterType = .lowPass
            band.frequency = 340
            band.bandwidth = 1.0
        case .clear:
            band.filterType = .bandPass
            band.frequency = 620
            band.bandwidth = 1.2
        }
    }

    private func startIfNeeded() {
        guard !isRunning else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)

        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        let sampleRate = Float(format.sampleRate)

        let node = AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            for frame in 0..<Int(frameCount) {
                self.smoothNoiseGain += (self.targetNoiseGain - self.smoothNoiseGain) * 0.0008
                let white = Float.random(in: -1.0...1.0)
                self.b0 = 0.997 * self.b0 + white * 0.029
                self.b1 = 0.985 * self.b1 + white * 0.032
                self.b2 = 0.950 * self.b2 + white * 0.048
                let pink = (self.b0 + self.b1 + self.b2 + white * 0.06) * 0.45

                var sample = pink * self.smoothNoiseGain

                if self.toneGain > 0.0005 {
                    self.tonePhase += (2.0 * Float.pi * self.toneFreq) / sampleRate
                    if self.tonePhase > 2.0 * Float.pi { self.tonePhase -= 2.0 * Float.pi }
                    sample += sin(self.tonePhase) * self.toneGain
                    self.toneGain *= self.toneDecay
                }

                let clamped = max(-0.85, min(0.85, sample))
                for buffer in ablPointer {
                    let ptr = buffer.mData?.assumingMemoryBound(to: Float.self)
                    ptr?[frame] = clamped
                }
            }
            return noErr
        }

        sourceNode = node
        engine.attach(node)
        engine.attach(eqNode)
        engine.connect(node, to: eqNode, format: format)
        engine.connect(eqNode, to: engine.mainMixerNode, format: format)
        applyWeatherFilter(currentWeather)

        do {
            try engine.start()
            isRunning = true
        } catch {
            isRunning = false
        }
    }
}
