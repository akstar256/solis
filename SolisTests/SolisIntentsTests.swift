import AppIntents
import Foundation
import Testing
@testable import Solis

@Suite("Solis App Intents & Entities")
struct SolisIntentsTests {
  @Test func sculptureAppEnumRoundTripsAllCases() {
    for style in SculptureStyle.allCases {
      let appEnum = SculptureAppEnum(sculpture: style)
      #expect(appEnum.sculptureStyle == style)
      #expect(SculptureAppEnum.caseDisplayRepresentations[appEnum] != nil)
    }
  }

  @Test func ritualEntityMapsFieldsFromFocusRitual() {
    let ritual = FocusRitual(
      title: "Studio Craft",
      durationMinutes: 60,
      sculpture: .vitro,
      soundscape: .hearth,
      symbolName: "pencil.and.ruler"
    )
    let entity = RitualEntity(ritual: ritual)
    #expect(entity.id == ritual.id)
    #expect(entity.title == "Studio Craft")
    #expect(entity.durationMinutes == 60)
    #expect(entity.sculpture == .vitro)
    #expect(entity.summary == "60 minutes · Vitro")
  }
}
