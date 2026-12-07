import SwiftUI

public struct LightLogView: View {
  public var store: RitualStore
  public var palette: SolarPalette
  @Environment(\.dismiss) private var dismiss

  public init(store: RitualStore, palette: SolarPalette) {
    self.store = store
    self.palette = palette
  }

  public var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 28) {
          todaySummarySection
          fourteenDaySolarRings
          sessionHistorySection
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
      }
      .navigationTitle("Light Log")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Done") { dismiss() }
        }
      }
    }
  }

  private var todaySummarySection: some View {
    let todayMinutes = store.totalMinutesToday()
    let todayCount = store.sessions(on: .now).count

    return HStack(alignment: .firstTextBaseline, spacing: 24) {
      VStack(alignment: .leading, spacing: 4) {
        Text("\(todayMinutes)")
          .font(.system(.largeTitle, design: .rounded, weight: .semibold))
          .monospacedDigit()
          .contentTransition(.numericText())
        Text("minutes in focus today")
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }

      Spacer()

      VStack(alignment: .trailing, spacing: 4) {
        Text("\(todayCount)")
          .font(.system(.title2, design: .rounded, weight: .medium))
          .monospacedDigit()
        Text("sessions")
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }
    }
    .padding(20)
    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
  }

  private var fourteenDaySolarRings: some View {
    let entries = store.dailyLightMinutes(days: 14)

    return VStack(alignment: .leading, spacing: 14) {
      Text("Fourteen Days")
        .font(.headline)

      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 7), spacing: 14) {
        ForEach(entries, id: \.date) { entry in
          let fill = min(Double(entry.minutes) / 120.0, 1.0)
          VStack(spacing: 6) {
            ZStack {
              Circle()
                .stroke(Color.secondary.opacity(0.18), lineWidth: 4)
              if fill > 0 {
                Circle()
                  .trim(from: 0, to: max(0.08, fill))
                  .stroke(palette.accent.color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                  .rotationEffect(.degrees(-90))
              }
            }
            .frame(width: 34, height: 34)

            Text(entry.date, format: .dateTime.day())
              .font(.caption2.monospacedDigit())
              .foregroundStyle(.secondary)
          }
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(entry.date.formatted(date: .abbreviated, time: .omitted))
          .accessibilityValue("\(entry.minutes) minutes")
        }
      }
    }
  }

  private var sessionHistorySection: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Recent Sessions")
        .font(.headline)

      if store.sessions.isEmpty {
        ContentUnavailableView {
          Label("Still Light", systemImage: "sun.horizon")
        } description: {
          Text("Completed sessions will gather here quietly.")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
      } else {
        LazyVStack(spacing: 10) {
          ForEach(store.sessions.prefix(40)) { session in
            HStack(spacing: 14) {
              Image(systemName: session.sculpture.symbolName)
                .font(.title3)
                .foregroundStyle(palette.accent.color)
                .frame(width: 32)

              VStack(alignment: .leading, spacing: 3) {
                Text(session.ritualTitle)
                  .font(.body.weight(.medium))
                HStack(spacing: 6) {
                  Text(session.startedAt, format: .dateTime.month().day().hour().minute())
                  Text("·")
                  Text(session.solarPhase.localizedTitle)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
              }

              Spacer()

              Text("\(session.completedMinutes)m")
                .font(.headline.monospacedDigit())
                .foregroundStyle(.primary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
          }
        }
      }
    }
  }
}
