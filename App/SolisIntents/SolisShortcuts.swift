import AppIntents

public struct SolisShortcuts: AppShortcutsProvider {
  public static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: StartFocusRitualIntent(),
      phrases: [
        "Start \(\.$ritual) in \(.applicationName)",
        "Begin focus in \(.applicationName)"
      ],
      shortTitle: "Start Focus Ritual",
      systemImageName: "sun.max"
    )
  }
}
