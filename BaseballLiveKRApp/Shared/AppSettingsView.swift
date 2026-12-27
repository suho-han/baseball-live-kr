import SwiftUI
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif
#if os(macOS)
import Sparkle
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

enum AppSettingsTab: CaseIterable, Identifiable {
    case team
    case display
    case menuBar
    case update
    case backend

    var id: Self { self }

    /// Tabs for the current platform, in display order.
    static var available: [AppSettingsTab] {
#if os(macOS)
        return allCases
#else
        return allCases.filter { $0 != .menuBar }
#endif
    }

    var title: String {
        switch self {
        case .backend: return "서버"
        case .team: return "응원팀"
        case .display: return "표시"
        case .menuBar: return "메뉴바"
        case .update: return "업데이트"
        }
    }

    var systemImage: String {
        switch self {
        case .backend: return "server.rack"
        case .team: return "star"
        case .display: return "circle.lefthalf.filled"
        case .menuBar: return "menubar.rectangle"
        case .update: return "arrow.down.circle"
        }
    }
}

struct AppSettingsView: View {
    @ObservedObject var viewModel: TodayGamesViewModel
    @ObservedObject var settings: BackendSettingsModel
    @ObservedObject var updateChecker: AppUpdateCheckModel
#if os(macOS)
    @EnvironmentObject private var sparkleUpdater: SparkleUpdateModel
    @AppStorage("kboLiveFontScale") private var fontScale = Double(KboFontScale.defaultValue)
#endif
    @Environment(\.colorScheme) private var colorScheme
    @State private var tabSelection: AppSettingsTab
    @Binding var appearanceMode: KboAppearanceMode
    @Binding var isMenuBarEnabled: Bool
    @Binding var isLaunchAtLoginEnabled: Bool
    let launchAtLoginStatusText: String
    let launchAtLoginDetailText: String
    let onRefreshLaunchAtLogin: () -> Void
    let onApplyBackendSettings: () -> Void
    private let usesInlineTabBar: Bool

    init(
        viewModel: TodayGamesViewModel,
        settings: BackendSettingsModel,
        updateChecker: AppUpdateCheckModel = AppUpdateCheckModel(),
        appearanceMode: Binding<KboAppearanceMode>,
        isMenuBarEnabled: Binding<Bool> = .constant(true),
        isLaunchAtLoginEnabled: Binding<Bool> = .constant(false),
        launchAtLoginStatusText: String = "꺼짐",
        launchAtLoginDetailText: String = "Mac에 로그인하면 Baseball LIVE KR을 자동으로 엽니다.",
        onRefreshLaunchAtLogin: @escaping () -> Void = {},
        onApplyBackendSettings: @escaping () -> Void,
        initialTab: AppSettingsTab = .team,
        usesInlineTabBar: Bool = false
    ) {
        self.viewModel = viewModel
        self.settings = settings
        self.updateChecker = updateChecker
        _appearanceMode = appearanceMode
        _isMenuBarEnabled = isMenuBarEnabled
        _isLaunchAtLoginEnabled = isLaunchAtLoginEnabled
        self.launchAtLoginStatusText = launchAtLoginStatusText
        self.launchAtLoginDetailText = launchAtLoginDetailText
        self.onRefreshLaunchAtLogin = onRefreshLaunchAtLogin
        self.onApplyBackendSettings = onApplyBackendSettings
        _tabSelection = State(initialValue: initialTab)
        self.usesInlineTabBar = usesInlineTabBar
    }

    var body: some View {
#if os(macOS)
        if usesInlineTabBar {
            VStack(spacing: 0) {
                inlineTabBar

                content(for: tabSelection)
            }
            .background(SettingsBackground())
        } else {
            toolbarTabView
        }
#else
        toolbarTabView
#endif
    }

    private var toolbarTabView: some View {
        TabView(selection: $tabSelection) {
            ForEach(AppSettingsTab.available) { tab in
                content(for: tab)
                    .tabItem {
                        Label(tab.title, systemImage: tab.systemImage)
                    }
                    .tag(tab)
            }
        }
    }

    @ViewBuilder
    private func content(for tab: AppSettingsTab) -> some View {
        switch tab {
        case .team:
            teamSettingsView
        case .display:
            displaySettingsView
        case .menuBar:
#if os(macOS)
            menuBarSettingsView
#else
            EmptyView()
#endif
        case .update:
            updateSettingsView
        case .backend:
            BackendSettingsView(settings: settings, onApply: onApplyBackendSettings)
        }
    }

#if os(macOS)
    private var inlineTabBar: some View {
        HStack(spacing: KboSpacingToken.xSmall) {
            ForEach(AppSettingsTab.available) { tab in
                inlineTabButton(for: tab)
            }
        }
        .padding(KboSpacingToken.xSmall)
        .background(KboSurfaceToken.glassControl)
        .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.large, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KboRadiusToken.large, style: .continuous)
                .stroke(KboSurfaceToken.glassBorder.opacity(0.7), lineWidth: 1)
        }
        .padding(.horizontal, KboSpacingToken.large)
        .padding(.vertical, KboSpacingToken.medium)
    }

    private func inlineTabButton(for tab: AppSettingsTab) -> some View {
        let isSelected = tabSelection == tab

        return Button {
            tabSelection = tab
        } label: {
            VStack(spacing: KboSpacingToken.xSmall) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(height: 18)

                Text(tab.title)
                    .font(KboTypographyToken.footnote)
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? KboTheme.primaryText : KboTheme.secondaryText)
            .frame(maxWidth: .infinity)
            .padding(.vertical, KboSpacingToken.small)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous)
                        .fill(KboSemanticColorToken.accentBlue.opacity(0.16))
                }
            }
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous)
                        .stroke(KboSemanticColorToken.accentBlue.opacity(0.38), lineWidth: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
#endif

    private var teamSettingsView: some View {
        SettingsPage {
            teamSettingsHeader

            LazyVGrid(columns: teamGridColumns, spacing: KboSpacingToken.small) {
                TeamClearSelectionCard(
                    isSelected: viewModel.selectedTeamID == nil
                ) {
                    viewModel.selectTeam(nil)
                }

                ForEach(viewModel.allTeams) { team in
                    TeamSelectionCard(
                        team: team,
                        isSelected: viewModel.selectedTeamID == team.id
                    ) {
                        viewModel.selectTeam(team.id)
                    }
                }
            }
        }
    }

    private var displaySettingsView: some View {
        SettingsPage {
            SettingsSection(title: "화면 모드") {
                Picker("화면 모드", selection: $appearanceMode) {
                    ForEach(KboAppearanceMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .padding(.vertical, KboSpacingToken.medium)
            }

#if os(macOS)
            SettingsSection(
                title: "글씨 크기",
                footer: "오늘 경기 화면과 메뉴바 창에 적용됩니다. 단축키 ⌘+, ⌘-로도 바꿀 수 있습니다."
            ) {
                SettingsRow(title: "크기") {
                    Text("\(Int((fontScale * 100).rounded()))%")
                        .font(KboTypographyToken.body)
                        .foregroundStyle(KboTheme.primaryText)
                        .monospacedDigit()

                    Stepper(
                        "글씨 크기",
                        value: $fontScale,
                        in: Double(KboFontScale.minimum)...Double(KboFontScale.maximum),
                        step: Double(KboFontScale.step)
                    )
                    .labelsHidden()

                    SettingsActionButton(
                        title: "기본 크기",
                        systemImage: "arrow.uturn.backward",
                        isDisabled: abs(fontScale - Double(KboFontScale.defaultValue)) < 0.001
                    ) {
                        fontScale = Double(KboFontScale.defaultValue)
                    }
                }

                SettingsDivider()

                SettingsRow(title: "미리보기") {
                    Text("한화 5 : 3 롯데")
                        .font(KboTypographyToken.headline(scaledBy: CGFloat(fontScale)))
                        .foregroundStyle(KboTheme.primaryText)
                }
            }
#endif
        }
    }

    private var teamGridColumns: [GridItem] {
        [
            GridItem(.adaptive(minimum: 240), spacing: KboSpacingToken.small)
        ]
    }

#if os(macOS)
    private static let teamSurfaceText = "오늘 화면과 메뉴바"
#else
    private static let teamSurfaceText = "오늘 화면과 위젯"
#endif

    private var teamSettingsHeader: some View {
        let selectedTeam = viewModel.selectedTeam
        let accentColor = selectedTeam.map { TeamColorResolver.color(forTeamID: $0.id) } ?? KboSemanticColorToken.accentBlue
        let foregroundColor = selectedTeam.map { TeamColorResolver.foregroundColor(forTeamID: $0.id, in: colorScheme) } ?? accentColor

        return KboGlassPanel(style: .navigation) {
            HStack(spacing: KboSpacingToken.medium) {
                ZStack {
                    RoundedRectangle(cornerRadius: KboRadiusToken.medium, style: .continuous)
                        .fill(accentColor.opacity(0.16))

                    Image(systemName: selectedTeam == nil ? "star" : "star.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(foregroundColor)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 5) {
                    Text(selectedTeam.map(\.koreanFullName) ?? "전체 경기")
                        .font(KboTypographyToken.headline)
                        .foregroundStyle(KboTheme.primaryText)

                    Text(selectedTeam.map { "\($0.name) 경기를 \(Self.teamSurfaceText)에서 먼저 보여줍니다." } ?? "응원팀을 고르면 \(Self.teamSurfaceText)에서 먼저 보여줍니다.")
                        .font(KboTypographyToken.footnote)
                        .foregroundStyle(KboTheme.secondaryText)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                selectedTeamStatusPill(selectedTeam: selectedTeam, accentColor: accentColor, foregroundColor: foregroundColor)
            }
            .padding(KboSpacingToken.large)
        }
    }

    private func selectedTeamStatusPill(selectedTeam: KboTeamOption?, accentColor: Color, foregroundColor: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: selectedTeam == nil ? "circle" : "checkmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))

            Text(selectedTeam?.name ?? "전체")
                .font(KboTypographyToken.caption)
                .lineLimit(1)
        }
        .foregroundStyle(selectedTeam == nil ? KboTheme.secondaryText : foregroundColor.mix(with: KboTheme.primaryText, by: 0.45))
        .padding(.horizontal, KboSpacingToken.medium)
        .padding(.vertical, KboSpacingToken.small)
        .background(accentColor.opacity(selectedTeam == nil ? 0.08 : 0.14))
        .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous)
                .stroke(accentColor.opacity(selectedTeam == nil ? 0.18 : 0.38), lineWidth: 1)
            RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous)
                .stroke(selectedTeam == nil ? Color.clear : KboColorToken.teamBorderLift, lineWidth: 1)
        }
    }

    private var updateSettingsView: some View {
        SettingsPage {
            SettingsSection(title: "버전") {
                SettingsRow(title: "현재 버전") {
                    SettingsValueText(text: currentVersionText)
                }

                SettingsDivider()

                SettingsRow(title: "업데이트 상태", detail: updateFailureMessage) {
                    updateStatusLabel
                }

                SettingsDivider()

                SettingsRow(title: "마지막 확인", detail: lastCheckedText) {
                    SettingsActionButton(
                        title: "업데이트 확인",
                        systemImage: "arrow.clockwise",
                        isDisabled: isCheckingForUpdates,
                        action: checkForUpdates
                    )
                }
            }

            SettingsSection(title: "앱 정보") {
                SettingsRow(title: "GitHub", detail: "변경 내역과 소스 코드를 볼 수 있습니다.") {
                    SettingsActionButton(
                        title: "페이지 열기",
                        systemImage: "arrow.up.right.square",
                        action: openRepositoryPage
                    )
                }
            }
        }
    }

    private var checkedUpToDateLabel: some View {
        SettingsStatusText(
            text: "최신 버전",
            systemImage: "checkmark.circle.fill",
            color: KboSemanticColorToken.success
        )
    }

    private var checkFailedLabel: some View {
        SettingsStatusText(
            text: "확인 실패",
            systemImage: "xmark.circle.fill",
            color: KboSemanticColorToken.danger
        )
    }

    private func updateAvailableLabel(_ title: String) -> some View {
        SettingsStatusText(
            text: title,
            systemImage: "arrow.down.circle.fill",
            color: KboSemanticColorToken.accentBlue
        )
    }

#if os(macOS)
    private var currentVersionText: String { sparkleUpdater.currentVersionText }
    private var lastCheckedText: String { sparkleUpdater.lastCheckedText }
    private var isCheckingForUpdates: Bool { sparkleUpdater.state == .checking }

    private var updateFailureMessage: String? {
        sparkleUpdater.state == .failed ? "업데이트 정보를 확인할 수 없습니다. 잠시 뒤 다시 확인해 주세요." : nil
    }

    private func checkForUpdates() {
        sparkleUpdater.checkForUpdates()
    }

    private func openRepositoryPage() {
        sparkleUpdater.openRepositoryPage()
    }

    @ViewBuilder
    private var updateStatusLabel: some View {
        switch sparkleUpdater.state {
        case .idle:
            SettingsValueText(text: "확인 전")
        case .checking:
            ProgressView()
                .controlSize(.small)
        case .upToDate:
            checkedUpToDateLabel
        case .updateAvailable(let version):
            updateAvailableLabel("새 버전 \(version)")
        case .failed:
            checkFailedLabel
        }
    }

    private var menuBarSettingsView: some View {
        SettingsPage {
            SettingsSection(title: "메뉴바") {
                SettingsRow(
                    title: "메뉴바에 표시",
                    detail: "메뉴바에 점수를 보여주고, 누르면 오늘 경기 창을 엽니다."
                ) {
                    Toggle("메뉴바에 표시", isOn: $isMenuBarEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            SettingsSection(title: "시작") {
                SettingsRow(title: "Mac 로그인 시 자동 실행", detail: launchAtLoginDetailText) {
                    if launchAtLoginNeedsAttention {
                        SettingsStatusText(
                            text: launchAtLoginStatusText,
                            systemImage: "exclamationmark.triangle.fill",
                            color: KboSemanticColorToken.warning
                        )
                    }

                    Toggle("Mac 로그인 시 자동 실행", isOn: $isLaunchAtLoginEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                .onAppear(perform: onRefreshLaunchAtLogin)
            }
        }
    }

    /// The switch already shows on and off; other states, such as a missing approval, need words.
    private var launchAtLoginNeedsAttention: Bool {
        launchAtLoginStatusText != (isLaunchAtLoginEnabled ? "켜짐" : "꺼짐")
    }
#else
    private var currentVersionText: String { updateChecker.currentVersionText }
    private var lastCheckedText: String { updateChecker.lastCheckedText }
    private var isCheckingForUpdates: Bool { updateChecker.state == .checking }

    private var updateFailureMessage: String? {
        guard case .failed(let message) = updateChecker.state else { return nil }
        return message
    }

    private func checkForUpdates() {
        Task {
            await updateChecker.checkForUpdates()
        }
    }

    private func openRepositoryPage() {
        updateChecker.openRepositoryPage()
    }

    @ViewBuilder
    private var updateStatusLabel: some View {
        switch updateChecker.state {
        case .idle:
            SettingsValueText(text: "확인 전")
        case .checking:
            ProgressView()
                .controlSize(.small)
        case .upToDate:
            checkedUpToDateLabel
        case .updateAvailable(let title):
            updateAvailableLabel(title)

            Button("열기") {
                updateChecker.openReleasePage()
            }
        case .noPublishedRelease:
            SettingsValueText(text: "공개 릴리스 없음")

            Button("열기") {
                updateChecker.openReleasePage()
            }
        case .failed:
            checkFailedLabel
        }
    }
#endif
}
