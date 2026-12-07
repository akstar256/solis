@preconcurrency import AVFoundation
import Foundation
import os

public actor ProceduralAudioEngine {
  public static let shared = ProceduralAudioEngine()

  private final class SynthRenderState: @unchecked Sendable {
    private let lock = OSAllocatedUnfairLock<Parameters>(initialState: Parameters())

    struct Parameters {
      var soundscape: AmbientSoundscape = .none
      var isSoundscapeEnabled: Bool = false
      var isSoundEffectsEnabled: Bool = true
      var sampleRate: Double = 44_100.0

      // Triggered one-shot counters (incremented on control thread, consumed on audio thread).
      var detentTriggerCount: UInt64 = 0
      var detentIsMajor: Bool = true
      var chimeTriggerCount: UInt64 = 0
      var revealChimeTriggerCount: UInt64 = 0
    }

    // Audio-thread-only DSP state (no lock needed inside render callback once parameters are copied).
    private var lastDetentCount: UInt64 = 0
    private var lastChimeCount: UInt64 = 0
    private var lastRevealCount: UInt64 = 0

    private var detentEnv: Float = 0
    private var detentPhase1: Float = 0
    private var detentPhase2: Float = 0
    private var detentFreq1: Float = 920
    private var detentFreq2: Float = 1540

    private var chimeEnv: Float = 0
    private var chimePhase1: Float = 0
    private var chimePhase2: Float = 0
    private var chimePhase3: Float = 0
    private var chimeGain: Float = 0.24

    private var lcgState: UInt32 = 0x1357_9BDF
    private var pinkB0: Float = 0
    private var pinkB1: Float = 0
    private var pinkB2: Float = 0
    private var brownState: Float = 0
    private var lpState: Float = 0
    private var bpLow: Float = 0
    private var bpBand: Float = 0
    private var windLFOPhase: Float = 0
    private var dropletEnv: Float = 0
    private var dropletPhase: Float = 0
    private var dropletFreq: Float = 2400
    private var soundscapeFade: Float = 0

    func updateSampleRate(_ rate: Double) {
      lock.withLock { $0.sampleRate = max(8000, rate) }
    }

    func setSoundscape(_ soundscape: AmbientSoundscape, enabled: Bool) {
      lock.withLock {
        $0.soundscape = soundscape
        $0.isSoundscapeEnabled = enabled
      }
    }

    func setSoundEffectsEnabled(_ enabled: Bool) {
      lock.withLock { $0.isSoundEffectsEnabled = enabled }
    }

    func triggerDetent(major: Bool) {
      lock.withLock {
        guard $0.isSoundEffectsEnabled else { return }
        $0.detentIsMajor = major
        $0.detentTriggerCount &+= 1
      }
    }

    func triggerCompletionChime() {
      lock.withLock {
        guard $0.isSoundEffectsEnabled else { return }
        $0.chimeTriggerCount &+= 1
      }
    }

    func triggerRevealShimmer() {
      lock.withLock {
        guard $0.isSoundEffectsEnabled else { return }
        $0.revealChimeTriggerCount &+= 1
      }
    }

    private func nextUniform() -> Float {
      lcgState = lcgState &* 1664525 &+ 1013904223
      let normalized = Float(lcgState >> 8) / Float(1 << 24)
      return normalized * 2.0 - 1.0
    }

    func render(frameCount: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>?) {
      let params = lock.withLock { $0 }
      let sr = Float(params.sampleRate)
      let twoPiOverSR = (2.0 * Float.pi) / sr

      if params.detentTriggerCount != lastDetentCount {
        lastDetentCount = params.detentTriggerCount
        detentEnv = params.detentIsMajor ? 0.22 : 0.10
        detentFreq1 = params.detentIsMajor ? 860.0 : 1120.0
        detentFreq2 = params.detentIsMajor ? 1480.0 : 1960.0
        detentPhase1 = 0
        detentPhase2 = 0
      }

      if params.chimeTriggerCount != lastChimeCount {
        lastChimeCount = params.chimeTriggerCount
        chimeEnv = 1.0
        chimeGain = 0.24
        chimePhase1 = 0
        chimePhase2 = 0
        chimePhase3 = 0
      }

      if params.revealChimeTriggerCount != lastRevealCount {
        lastRevealCount = params.revealChimeTriggerCount
        chimeEnv = 0.65
        chimeGain = 0.13
        chimePhase1 = 0
        chimePhase2 = 0
        chimePhase3 = 0
      }

      let targetFade: Float = (params.isSoundscapeEnabled && params.soundscape != .none) ? 1.0 : 0.0
      let fadeStep: Float = 1.0 / (sr * 0.35)
      let detentDecay = exp(-1.0 / (sr * 0.016))
      let chimeDecay = exp(-1.0 / (sr * 1.85))
      let dropletDecay = exp(-1.0 / (sr * 0.032))

      for i in 0..<frameCount {
        var sample: Float = 0

        // 1. Wooden/Stone Detent Micro-Tick
        if detentEnv > 0.0001 {
          let tone = sin(detentPhase1) * 0.68 + sin(detentPhase2) * 0.32
          sample += tone * detentEnv
          detentPhase1 += detentFreq1 * twoPiOverSR
          detentPhase2 += detentFreq2 * twoPiOverSR
          if detentPhase1 > 2 * .pi { detentPhase1 -= 2 * .pi }
          if detentPhase2 > 2 * .pi { detentPhase2 -= 2 * .pi }
          detentEnv *= detentDecay
        }

        // 2. Singing-Bowl Harmonic Chime
        if chimeEnv > 0.0001 {
          let fundamental = sin(chimePhase1) * 0.58
          let fifth = sin(chimePhase2) * 0.27 * chimeEnv
          let shimmer = sin(chimePhase3) * 0.15 * chimeEnv * chimeEnv
          sample += (fundamental + fifth + shimmer) * chimeEnv * chimeGain
          chimePhase1 += 432.0 * twoPiOverSR
          chimePhase2 += 648.8 * twoPiOverSR
          chimePhase3 += 1188.0 * twoPiOverSR
          if chimePhase1 > 2 * .pi { chimePhase1 -= 2 * .pi }
          if chimePhase2 > 2 * .pi { chimePhase2 -= 2 * .pi }
          if chimePhase3 > 2 * .pi { chimePhase3 -= 2 * .pi }
          chimeEnv *= chimeDecay
        }

        // 3. Ambient Soundscape
        if soundscapeFade < targetFade {
          soundscapeFade = min(targetFade, soundscapeFade + fadeStep)
        } else if soundscapeFade > targetFade {
          soundscapeFade = max(targetFade, soundscapeFade - fadeStep)
        }

        if soundscapeFade > 0.0005 {
          let white = nextUniform()
          pinkB0 = 0.99765 * pinkB0 + white * 0.0990460
          pinkB1 = 0.96300 * pinkB1 + white * 0.2965164
          pinkB2 = 0.57000 * pinkB2 + white * 1.0526913
          let pink = (pinkB0 + pinkB1 + pinkB2 + white * 0.1848) * 0.055

          brownState = (brownState + white * 0.02) * 0.996

          var ambient: Float = 0
          switch params.soundscape {
          case .none:
            ambient = 0
          case .rain:
            lpState = lpState * 0.86 + pink * 0.14
            if dropletEnv < 0.001 && abs(white) > 0.9972 {
              dropletEnv = 0.018
              dropletFreq = 1800.0 + abs(white) * 1400.0
              dropletPhase = 0
            }
            let drop = sin(dropletPhase) * dropletEnv
            dropletPhase += dropletFreq * twoPiOverSR
            if dropletPhase > 2 * .pi { dropletPhase -= 2 * .pi }
            dropletEnv *= dropletDecay
            ambient = lpState * 0.95 + drop
          case .hearth:
            lpState = lpState * 0.96 + brownState * 0.08
            let crackle = (abs(white) > 0.9988) ? white * 0.035 : 0.0
            ambient = lpState * 1.45 + crackle
          case .wind:
            let lfo = 0.5 + 0.5 * sin(windLFOPhase)
            windLFOPhase += 0.11 * twoPiOverSR
            if windLFOPhase > 2 * .pi { windLFOPhase -= 2 * .pi }
            let cutoff = 0.035 + 0.055 * lfo
            bpLow += cutoff * bpBand
            let high = pink - bpLow - 0.55 * bpBand
            bpBand += cutoff * high
            ambient = bpBand * (0.45 + 0.35 * lfo)
          }

          sample += ambient * soundscapeFade
        }

        let clamped = max(-0.85, min(0.85, sample))
        left[i] = clamped
        right?[i] = clamped
      }
    }
  }

  private let synthState = SynthRenderState()
  private var engine: AVAudioEngine?
  private var sourceNode: AVAudioSourceNode?
  private var isEngineRunning = false
  private var inactiveObserver: NSObjectProtocol?
  private var resumeObserver: NSObjectProtocol?
  private var configObserver: NSObjectProtocol?

  private var activeSoundscape: AmbientSoundscape = .none
  private var isSoundscapeEnabled = false
  private var isSoundEffectsEnabled = true

  private init() {}

  public func configure(
    soundscape: AmbientSoundscape,
    soundscapeEnabled: Bool,
    soundEffectsEnabled: Bool
  ) {
    activeSoundscape = soundscape
    isSoundscapeEnabled = soundscapeEnabled
    isSoundEffectsEnabled = soundEffectsEnabled
    synthState.setSoundscape(soundscape, enabled: soundscapeEnabled)
    synthState.setSoundEffectsEnabled(soundEffectsEnabled)

    if soundscapeEnabled && soundscape != .none {
      ensureStarted()
    } else if !soundEffectsEnabled && !soundscapeEnabled {
      stopIfIdle()
    }
  }

  public func playDialDetent(major: Bool) {
    guard isSoundEffectsEnabled else { return }
    ensureStarted()
    synthState.triggerDetent(major: major)
  }

  public func playCompletionChime() {
    guard isSoundEffectsEnabled else { return }
    ensureStarted()
    synthState.triggerCompletionChime()
  }

  public func playRevealShimmer() {
    guard isSoundEffectsEnabled else { return }
    ensureStarted()
    synthState.triggerRevealShimmer()
  }

  public func stopAll() {
    engine?.stop()
    isEngineRunning = false
  }

  private func stopIfIdle() {
    if !isSoundscapeEnabled && !isSoundEffectsEnabled {
      stopAll()
    }
  }

  private func ensureStarted() {
    if isEngineRunning, engine?.isRunning == true { return }

    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
      try session.setActive(true)
    } catch {
      return
    }

    if engine == nil {
      let newEngine = AVAudioEngine()
      let outputFormat = newEngine.outputNode.outputFormat(forBus: 0)
      let sampleRate = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 44_100.0
      synthState.updateSampleRate(sampleRate)

      let renderFormat = AVAudioFormat(
        standardFormatWithSampleRate: sampleRate,
        channels: max(1, min(2, outputFormat.channelCount))
      ) ?? outputFormat

      let state = synthState
      let node = AVAudioSourceNode(format: renderFormat) { _, _, frameCount, audioBufferList -> OSStatus in
        let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
        guard let leftPtr = abl[0].mData?.assumingMemoryBound(to: Float.self) else {
          return noErr
        }
        let rightPtr = abl.count > 1 ? abl[1].mData?.assumingMemoryBound(to: Float.self) : nil
        state.render(frameCount: Int(frameCount), left: leftPtr, right: rightPtr)
        return noErr
      }

      newEngine.attach(node)
      do {
        try newEngine.connectNode(node, to: newEngine.mainMixerNode, format: renderFormat)
      } catch {
        return
      }
      engine = newEngine
      sourceNode = node
      installObservers()
    }

    do {
      try engine?.start()
      isEngineRunning = true
    } catch {
      isEngineRunning = false
    }
  }

  private func installObservers() {
    guard inactiveObserver == nil else { return }

    inactiveObserver = NotificationCenter.default.addObserver(
      forName: AVAudioSession.didBecomeInactiveNotification,
      object: nil,
      queue: nil
    ) { [weak self] _ in
      Task {
        await self?.handleDidBecomeInactive()
      }
    }

    resumeObserver = NotificationCenter.default.addObserver(
      forName: AVAudioSession.resumptionRecommendationNotification,
      object: nil,
      queue: nil
    ) { [weak self] _ in
      Task {
        await self?.handleResumptionRecommendation()
      }
    }

    configObserver = NotificationCenter.default.addObserver(
      forName: .AVAudioEngineConfigurationChange,
      object: nil,
      queue: nil
    ) { [weak self] _ in
      Task {
        await self?.handleConfigurationChange()
      }
    }
  }

  private func handleDidBecomeInactive() {
    isEngineRunning = false
  }

  private func handleResumptionRecommendation() {
    if isSoundscapeEnabled && activeSoundscape != .none {
      ensureStarted()
    }
  }

  private func handleConfigurationChange() {
    isEngineRunning = false
    if isSoundscapeEnabled && activeSoundscape != .none {
      ensureStarted()
    }
  }
}
