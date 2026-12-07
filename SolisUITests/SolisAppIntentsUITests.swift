import AppIntentsTesting
import XCTest

@available(iOS 27.0, *)
final class SolisAppIntentsUITests: XCTestCase {
  private let definitions = IntentDefinitions(
    bundleIdentifier: "app.bitrig.new.c39a4374-655d-4042-be57-78d3a8ce0a65"
  )

  func testRitualEntityQueryResolvesSuggestedAndMatchingRituals() async throws {
    let ritualEntity = definitions.entities["RitualEntity"]
    let suggested = try await ritualEntity.suggestedEntities()
    XCTAssertFalse(suggested.isEmpty)

    let first = try XCTUnwrap(suggested.first)
    let firstTitle: String = try first.title
    let matched = try await ritualEntity.entities(matching: firstTitle)
    XCTAssertFalse(matched.isEmpty)
  }

  func testStartPauseAndExtendIntentsRunOutOfProcess() async throws {
    let ritualEntity = definitions.entities["RitualEntity"]
    let suggested = try await ritualEntity.suggestedEntities()
    let chosen = try XCTUnwrap(suggested.first)
    let expectedTitle: String = try chosen.title

    let startResult = try await definitions.intents["StartFocusRitualIntent"]
      .makeIntent(ritual: chosen)
      .run()
    let startedTitle: String = try startResult.value.title
    XCTAssertEqual(startedTitle, expectedTitle)

    try await definitions.intents["TogglePauseFocusIntent"]
      .makeIntent()
      .run()

    try await definitions.intents["ExtendFocusFiveMinutesIntent"]
      .makeIntent()
      .run()
  }
}
