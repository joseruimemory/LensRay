import XCTest
@testable import LensRayApp

/// The gun keeps its settings (mode, curvature, mute, the count of lenses made) in the defaults it was given: the
/// app's own, or a suite of the tests' own, never the test runner's or the app's domain (group B audit, RGB-11).
/// They are remembered across launches, mute included (RGB-06).
@MainActor
final class SettingsDefaultsTests: XCTestCase {
    private static let keys = ["lensray.mode", "lensray.curvature", "lensray.muted", "lensray.lifetime"]

    private func standardValues() -> [String: String] {
        var out: [String: String] = [:]
        for key in Self.keys { out[key] = UserDefaults.standard.object(forKey: key).map { "\($0)" } }
        return out
    }

    func testSettingsLiveInTheDefaultsTheGunWasGivenAndMuteIsRemembered() async throws {
        let suite = TestDefaults()
        defer { suite.remove() }
        let source = try RenderSnapshotTests.gradientPNG(width: 96, height: 64)
        defer { try? FileManager.default.removeItem(at: source.deletingLastPathComponent()) }
        let standardBefore = standardValues()

        let vm = LensRayViewModel(defaults: suite.defaults)
        vm.isMuted = true // the test machine stays silent
        vm.selectMode(.caustic)
        vm.selectCurvature(.crystal)
        vm.loadSourceURL(source)
        vm.zapCurrent()
        for _ in 0..<1000 where vm.isZapping { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertNotNil(vm.currentOutputURL, "the ZAP gave a result")
        XCTAssertTrue(suite.defaults.bool(forKey: "lensray.muted"))
        XCTAssertEqual(suite.defaults.string(forKey: "lensray.mode"), "caustic")
        XCTAssertEqual(suite.defaults.string(forKey: "lensray.curvature"), "crystal")
        XCTAssertEqual(suite.defaults.integer(forKey: "lensray.lifetime"), 1)

        let relaunched = LensRayViewModel(defaults: suite.defaults)
        XCTAssertTrue(relaunched.isMuted, "mute survives a relaunch")
        XCTAssertEqual(relaunched.selectedMode, .caustic)
        XCTAssertEqual(relaunched.selectedCurvature, .crystal)
        XCTAssertEqual(relaunched.lifetimeLenses, 1)
        XCTAssertEqual(standardValues(), standardBefore, "nothing goes to UserDefaults.standard")
        vm.clearChamber()
    }
}
