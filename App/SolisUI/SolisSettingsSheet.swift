import SwiftUI

public struct SolisSettingsSheet: View {
  @Bindable public var store: RitualStore
  public var tiltController: TiltMotionController
  @Environment(\.dismiss) private var dismiss

  @State private var useRealSolarTime: Bool
  @State private var manualSolarHour: Double

  public init(store: RitualStore, tiltController: TiltMotionController) {
    self.store = store
    self.tiltController = tiltController
    self._useRealSolarTime = State(initialValue: store.solarHourOverride == nil)
    self._manualSolarHour = State(initialValue: store.solarHourOverride ?? 12.5)
  }

  public var body: some View {
    NavigationStack {
      Form {
        Section("Solar Atmosphere") {
          Toggle("Follow Real Solar Time", isOn: $useRealSolarTime)
            .onChange(of: useRealSolarTime) { _, followsRealTime in
              withAnimation(.smooth(duration: 0.45)) {
                store.solarHourOverride = followsRealTime ? nil : manualSolarHour
              }
            }

          if !useRealSolarTime {
            VStack(alignment: .leading, spacing: 8) {
              HStack {
                Text("Preview Hour")
                Spacer()
                Text(formattedHour(manualSolarHour))
                  .monospacedDigit()
                  .foregroundStyle(.secondary)
              }
              Slider(value: $manualSolarHour, in: 0...23.9) {
                Text("Preview Hour")
              } minimumValueLabel: {
                Image(systemName: "moon.stars").font(.caption)
              } maximumValueLabel: {
                Image(systemName: "sun.max").font(.caption)
              }
              .onChange(of: manualSolarHour) { _, newHour in
                store.solarHourOverride = newHour
              }
            }
          }
        }

        Section("Sound & Tactile Instrument") {
          Toggle("Wooden Detents & Completion Chime", isOn: $store.isSoundEffectsEnabled)
          Toggle("Ambient Soundscape", isOn: $store.isSoundscapeEnabled)

          Picker("Soundscape", selection: $store.selectedSoundscape) {
            ForEach(AmbientSoundscape.allCases) { item in
              Label {
                Text(item.localizedTitle)
              } icon: {
                Image(systemName: item.symbolName)
              }
              .tag(item)
            }
          }

          Button("Recalibrate Desk Tilt", systemImage: "level") {
            tiltController.recalibrate()
          }
        }

        Section("Experience") {
          Button("Replay Interactive Onboarding", systemImage: "arrow.counterclockwise") {
            dismiss()
            withAnimation(.smooth(duration: 0.5)) {
              store.resetOnboarding()
            }
          }
        }
      }
      .navigationTitle("Solis Studio")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Done") { dismiss() }
        }
      }
    }
  }

  private func formattedHour(_ hour: Double) -> String {
    let totalMinutes = Int((hour * 60.0).rounded()) % (24 * 60)
    let h = totalMinutes / 60
    let m = totalMinutes % 60
    return String(format: "%02d:%02d", h, m)
  }
}
