import SwiftUI
#if canImport(AppKit)
import AppKit
import Combine
#endif
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif
#if canImport(BaseballLiveKRFeatures)
import BaseballLiveKRFeatures
#endif

#if canImport(AppKit)
@MainActor
final class MenuBarStatusItemController: NSObject, ObservableObject {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private weak var viewModel: TodayGamesViewModel?
    private weak var navigationModel: AppNavigationModel?
    private var fontScale = KboFontScale.defaultValue
    private var colorScheme: ColorScheme?
    private var openMainWindow: (() -> Void)?
    private var viewModelObservation: AnyCancellable?

    func update(
        isEnabled: Bool,
        viewModel: TodayGamesViewModel,
        navigationModel: AppNavigationModel,
        fontScale: CGFloat,
        colorScheme: ColorScheme?,
        openMainWindow: @escaping () -> Void
    ) {
        if self.viewModel !== viewModel {
            observe(viewModel)
        }
        self.viewModel = viewModel
        self.navigationModel = navigationModel
        self.fontScale = KboFontScale.clamped(fontScale)
        self.colorScheme = colorScheme
        self.openMainWindow = openMainWindow

        if isEnabled {
            ensureStatusItem()
            updateScore()
            updatePopoverContent()
        } else {
            removeStatusItem()
        }
    }

    private func ensureStatusItem() {
        guard statusItem == nil else { return }

        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = BaseballLiveKRmacOSApp.menuBarItemAutosaveName
        statusItem.behavior = [.removalAllowed]
        configureButton(statusItem.button)
        self.statusItem = statusItem
    }

    private func configureButton(_ button: NSStatusBarButton?) {
        guard let button else { return }

        button.image = NSImage(
            systemSymbolName: BaseballLiveKRmacOSApp.menuBarItemSystemImage,
            accessibilityDescription: BaseballLiveKRmacOSApp.menuBarItemTitle
        )
        button.imagePosition = .imageOnly
        button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        button.toolTip = BaseballLiveKRmacOSApp.menuBarItemTitle
        button.setAccessibilityLabel(BaseballLiveKRmacOSApp.menuBarItemTitle)
        button.identifier = NSUserInterfaceItemIdentifier(BaseballLiveKRmacOSApp.menuBarItemAccessibilityIdentifier)
        button.target = self
        button.action = #selector(togglePopover(_:))
    }

    private func observe(_ viewModel: TodayGamesViewModel) {
        // objectWillChange fires before the new values are set, so read them on the next main queue turn.
        viewModelObservation = viewModel.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateScore()
            }
    }

    private func updateScore() {
        guard let button = statusItem?.button, let viewModel else { return }

        let scoreText = viewModel.menuBarGame.flatMap { GameProjectionFormatter.menuBarScoreText(for: $0) }
        let title = scoreText ?? ""
        // Dim the item when updates are failing so an old score does not look current.
        let isStale = viewModel.errorMessage != nil
        let label = [BaseballLiveKRmacOSApp.menuBarItemTitle, scoreText, isStale ? "갱신 지연" : nil]
            .compactMap { $0 }
            .joined(separator: " · ")

        if button.title != title {
            button.title = title
            button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        }
        if button.appearsDisabled != isStale {
            button.appearsDisabled = isStale
        }
        if button.toolTip != label {
            button.toolTip = label
            button.setAccessibilityLabel(label)
        }
    }

    private func updatePopoverContent() {
        guard let viewModel, let navigationModel else { return }

        let rootView = MenuBarDashboardView(
            viewModel: viewModel,
            navigationModel: navigationModel,
            openMainWindow: { [weak self] in
                self?.closePopover()
                self?.openMainWindow?()
            }
        )
        .environment(\.kboFontScale, fontScale)
        .preferredColorScheme(colorScheme)

        let hostingController = NSHostingController(rootView: AnyView(rootView))

        if let popover {
            popover.contentViewController = hostingController
        } else {
            let popover = NSPopover()
            popover.behavior = .transient
            popover.contentViewController = hostingController
            self.popover = popover
        }
    }

    private func removeStatusItem() {
        closePopover()

        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }

        statusItem = nil
        popover = nil
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard let button = statusItem?.button else { return }

        if popover?.isShown == true {
            closePopover()
        } else {
            updatePopoverContent()
            NSApp.activate(ignoringOtherApps: true)
            popover?.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    private func closePopover() {
        popover?.performClose(nil)
    }
}
#endif
