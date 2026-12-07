import SwiftUI

public struct DailyRhythmSheet: View {
  @Bindable public var store: RitualStore
  public var engine: FocusTimerEngine
  public var palette: SolarPalette

  @Environment(\.dismiss) private var dismiss
  @State private var editingRitual: FocusRitual?
  @State private var isCreatingNew = false
  @State private var ritualPendingDelete: FocusRitual?
  @State private var showArchived = false

  public init(store: RitualStore, engine: FocusTimerEngine, palette: SolarPalette) {
    self.store = store
    self.engine = engine
    self.palette = palette
  }

  public var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          if store.activeRituals.isEmpty {
            ContentUnavailableView {
              Label("No Active Rituals", systemImage: "circle.hexagongrid")
            } description: {
              Text("Create a focus ritual or restore the curated presets to build your daily rhythm.")
            } actions: {
              Button("Restore Presets") {
                withAnimation(.spring(duration: 0.45, bounce: 0.25)) {
                  for preset in FocusRitual.presets where !store.rituals.contains(where: { $0.id == preset.id }) {
                    store.addRitual(preset)
                  }
                  for preset in FocusRitual.presets {
                    store.unarchiveRitual(id: preset.id)
                  }
                }
              }
              .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
          } else {
            Text("Drag to reorder your queue. Swipe a ritual to start, duplicate, or archive.")
              .font(.footnote)
              .foregroundStyle(.secondary)
              .padding(.horizontal, 20)

            LazyVStack(spacing: 12) {
              ForEach(store.activeRituals) { ritual in
                RitualQueueRow(
                  ritual: ritual,
                  isActive: store.activeRitualID == ritual.id,
                  accentColor: palette.accent.color,
                  onSelect: {
                    selectAndStart(ritual, startImmediately: false)
                  }
                )
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                  Button("Begin", systemImage: "play.fill") {
                    selectAndStart(ritual, startImmediately: true)
                  }
                  .tint(palette.accent.color)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                  Button("Archive", systemImage: "archivebox", role: .destructive) {
                    withAnimation(.smooth) {
                      store.archiveRitual(id: ritual.id)
                    }
                  }
                  Button("Duplicate", systemImage: "plus.square.on.square") {
                    withAnimation(.spring(duration: 0.4, bounce: 0.2)) {
                      store.duplicateRitual(ritual)
                    }
                  }
                  .tint(.secondary)
                  Button("Edit", systemImage: "slider.horizontal.3") {
                    editingRitual = ritual
                  }
                  .tint(.orange)
                }
              }
              .reorderable()
            }
            .padding(.horizontal, 20)
            .reorderContainer(for: FocusRitual.self) { difference in
              let targetID: UUID? = switch difference.destination.position {
              case .before(let id): id
              case .end: nil
              }
              withAnimation(.spring(duration: 0.35, bounce: 0.2)) {
                store.applyReorder(sources: difference.sources, before: targetID)
              }
            }
          }

          if !store.archivedRituals.isEmpty {
            DisclosureGroup("Archived Rituals (\(store.archivedRituals.count))", isExpanded: $showArchived) {
              LazyVStack(spacing: 10) {
                ForEach(store.archivedRituals) { ritual in
                  HStack(spacing: 14) {
                    Image(systemName: ritual.symbolName)
                      .foregroundStyle(.secondary)
                      .frame(width: 28)

                    VStack(alignment: .leading, spacing: 2) {
                      Text(ritual.title)
                        .font(.subheadline.weight(.medium))
                      Text("\(ritual.durationMinutes) min · \(ritual.sculpture.localizedTitle)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("Restore") {
                      withAnimation(.smooth) {
                        store.unarchiveRitual(id: ritual.id)
                      }
                    }
                    .font(.caption.weight(.medium))
                    .buttonStyle(.bordered)

                    Button("Delete", systemImage: "trash", role: .destructive) {
                      ritualPendingDelete = ritual
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                  }
                  .padding(14)
                  .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
              }
              .padding(.top, 8)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
          }
        }
        .padding(.vertical, 16)
      }
      .swipeActionsContainer()
      .navigationTitle("Daily Rhythm")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Button("Done") {
            dismiss()
          }
        }
        ToolbarItem(placement: .topBarTrailing) {
          Button("New Ritual", systemImage: "plus") {
            isCreatingNew = true
          }
        }
      }
      .confirmationDialog(
        "Delete Ritual Permanently?",
        item: $ritualPendingDelete
      ) { ritual in
        Button("Delete \(ritual.title)", role: .destructive) {
          withAnimation(.smooth) {
            store.deleteRitual(id: ritual.id)
          }
        }
      } message: { ritual in
        Text("\(ritual.title) will be removed from your saved rituals.")
      }
      .sheet(item: $editingRitual) { ritual in
        RitualEditorSheet(
          ritual: ritual,
          isNew: false,
          onSave: { updated in
            store.updateRitual(updated)
            if store.activeRitualID == updated.id && engine.phase == .idle {
              engine.selectRitual(updated)
              store.selectedSculpture = updated.sculpture
            }
          }
        )
      }
      .sheet(isPresented: $isCreatingNew) {
        RitualEditorSheet(
          ritual: FocusRitual(
            title: "",
            durationMinutes: 25,
            sculpture: store.selectedSculpture,
            soundscape: store.selectedSoundscape,
            symbolName: "circle.hexagongrid"
          ),
          isNew: true,
          onSave: { created in
            store.addRitual(created)
            store.activeRitualID = created.id
            if engine.phase == .idle {
              engine.selectRitual(created)
            }
          }
        )
      }
    }
  }

  private func selectAndStart(_ ritual: FocusRitual, startImmediately: Bool) {
    store.activeRitualID = ritual.id
    store.selectedSculpture = ritual.sculpture
    store.selectedSoundscape = ritual.soundscape
    store.isSoundscapeEnabled = ritual.soundscape != .none

    if startImmediately {
      engine.start(ritual: ritual)
      dismiss()
    } else if engine.phase == .idle {
      engine.selectRitual(ritual)
      dismiss()
    } else {
      dismiss()
    }
  }
}

private struct RitualQueueRow: View {
  var ritual: FocusRitual
  var isActive: Bool
  var accentColor: Color
  var onSelect: () -> Void

  var body: some View {
    Button(action: onSelect) {
      HStack(spacing: 14) {
        Image(systemName: ritual.symbolName)
          .font(.title3)
          .foregroundStyle(isActive ? accentColor : .secondary)
          .frame(width: 34, height: 34)
          .background(
            Circle()
              .fill(isActive ? accentColor.opacity(0.14) : Color.secondary.opacity(0.1))
          )

        VStack(alignment: .leading, spacing: 3) {
          Text(ritual.title)
            .font(.headline)
            .foregroundStyle(.primary)

          HStack(spacing: 6) {
            Text("\(ritual.durationMinutes) min")
              .monospacedDigit()
            Text("·")
            Text(ritual.sculpture.localizedTitle)
            if ritual.soundscape != .none {
              Text("·")
              Text(ritual.soundscape.localizedTitle)
            }
          }
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .lineLimit(1)
        }

        Spacer()

        if isActive {
          Image(systemName: "checkmark.circle.fill")
            .foregroundStyle(accentColor)
            .accessibilityLabel("Selected")
        }
      }
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(
        RoundedRectangle(cornerRadius: 18, style: .continuous)
          .fill(isActive ? accentColor.opacity(0.08) : Color.secondary.opacity(0.07))
      )
      .overlay {
        if isActive {
          RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(accentColor.opacity(0.4), lineWidth: 1.2)
        }
      }
    }
    .buttonStyle(.plain)
  }
}

private struct RitualEditorSheet: View {
  @State private var title: String
  @State private var durationMinutes: Double
  @State private var sculpture: SculptureStyle
  @State private var soundscape: AmbientSoundscape
  @State private var symbolName: String

  private let originalID: UUID
  private let isNew: Bool
  private let onSave: (FocusRitual) -> Void
  @Environment(\.dismiss) private var dismiss

  init(ritual: FocusRitual, isNew: Bool, onSave: @escaping (FocusRitual) -> Void) {
    self.originalID = ritual.id
    self.isNew = isNew
    self.onSave = onSave
    self._title = State(initialValue: ritual.title)
    self._durationMinutes = State(initialValue: Double(ritual.durationMinutes))
    self._sculpture = State(initialValue: ritual.sculpture)
    self._soundscape = State(initialValue: ritual.soundscape)
    self._symbolName = State(initialValue: ritual.symbolName)
  }

  var body: some View {
    NavigationStack {
      Form {
        Section("Ritual") {
          TextField("Title (e.g. Deep Study)", text: $title)
          VStack(alignment: .leading, spacing: 8) {
            HStack {
              Text("Duration")
              Spacer()
              Text("\(Int(durationMinutes)) min")
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }
            Slider(value: $durationMinutes, in: 5...120, step: 5) {
              Text("Duration")
            } minimumValueLabel: {
              Text("5m").font(.caption)
            } maximumValueLabel: {
              Text("120m").font(.caption)
            }
          }
        }

        Section("Instrument & Soundscape") {
          Picker("Sculpture", selection: $sculpture) {
            ForEach(SculptureStyle.allCases) { style in
              Label {
                Text(style.localizedTitle)
              } icon: {
                Image(systemName: style.symbolName)
              }
              .tag(style)
            }
          }

          Picker("Soundscape", selection: $soundscape) {
            ForEach(AmbientSoundscape.allCases) { item in
              Label {
                Text(item.localizedTitle)
              } icon: {
                Image(systemName: item.symbolName)
              }
              .tag(item)
            }
          }
        }

        Section("Symbol") {
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))], spacing: 12) {
            ForEach(FocusRitual.availableSymbols, id: \.self) { symbol in
              Button {
                symbolName = symbol
              } label: {
                Image(systemName: symbol)
                  .font(.title3)
                  .frame(width: 44, height: 44)
                  .background(
                    Circle()
                      .fill(symbolName == symbol ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.08))
                  )
                  .overlay {
                    if symbolName == symbol {
                      Circle().stroke(Color.accentColor, lineWidth: 1.5)
                    }
                  }
              }
              .buttonStyle(.plain)
              .accessibilityLabel(symbol)
            }
          }
          .padding(.vertical, 6)
        }
      }
      .navigationTitle(isNew ? "New Ritual" : "Edit Ritual")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") {
            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let saved = FocusRitual(
              id: originalID,
              title: trimmed.isEmpty ? "Focus Block" : trimmed,
              durationMinutes: Int(durationMinutes),
              sculpture: sculpture,
              soundscape: soundscape,
              symbolName: symbolName,
              isArchived: false
            )
            onSave(saved)
            dismiss()
          }
        }
      }
    }
  }
}
