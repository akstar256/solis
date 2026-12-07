import Testing
@testable import Solis

@Suite("Solis Scaffolding")
struct SolisBaselineTests {
  @Test func bundleTargetLoads() {
    #expect(Bool(true))
  }
}
