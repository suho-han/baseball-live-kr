import XCTest
@testable import BaseballLiveKR

@MainActor
final class MenuBarStatusItemControllerTests: XCTestCase {
    private let autosaveName = "kr.suhohan.baseballlivekr.menubar.tests"
    private let viewModel = TodayGamesViewModel(client: BackendSettingsModel().makeClient(), selectedTeamID: "HH")
    private let navigationModel = AppNavigationModel()

    override func tearDown() async throws {
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.contains(autosaveName) {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    func testHidingTheIconReportsRemovalAndTurningOnShowsItAgain() async {
        let controller = MenuBarStatusItemController(autosaveName: autosaveName)
        let removed = expectation(description: "removal reported")
        removed.assertForOverFulfill = false

        update(controller, isEnabled: true) { removed.fulfill() }
        XCTAssertEqual(controller.statusItem?.isVisible, true)

        controller.statusItem?.isVisible = false
        await fulfillment(of: [removed], timeout: 2)

        update(controller, isEnabled: false) {}
        XCTAssertNil(controller.statusItem)

        update(controller, isEnabled: true) {}
        XCTAssertEqual(controller.statusItem?.isVisible, true)

        update(controller, isEnabled: false) {}
    }

    private func update(
        _ controller: MenuBarStatusItemController,
        isEnabled: Bool,
        onRemovedByUser: @escaping () -> Void
    ) {
        controller.update(
            isEnabled: isEnabled,
            viewModel: viewModel,
            navigationModel: navigationModel,
            fontScale: 1,
            colorScheme: nil,
            openMainWindow: {},
            onRemovedByUser: onRemovedByUser
        )
    }
}
