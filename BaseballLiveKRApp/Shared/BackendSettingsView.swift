import SwiftUI

struct BackendSettingsView: View {
    @ObservedObject var settings: BackendSettingsModel
    @State private var hasCheckedHealth = false
    let onApply: () -> Void

    var body: some View {
        SettingsPage {
            connectionSection

            // Only one preset is selectable today, so there is no choice to show.
            if settings.selectablePresets.count > 1 {
                presetSection
            }
        }
        .task {
            guard hasCheckedHealth == false else { return }
            hasCheckedHealth = true
            await settings.checkHealth()
        }
    }

    private var connectionSection: some View {
        SettingsSection(
            title: "경기 서버",
            footer: "경기 점수와 순위를 받아오는 서버입니다. 점수가 갱신되지 않을 때 여기서 연결을 확인할 수 있습니다."
        ) {
            SettingsRow(title: "연결 상태", detail: failureMessage) {
                connectionStatus
            }

            SettingsDivider()

            SettingsRow(title: "연결 다시 확인") {
                SettingsActionButton(
                    title: "확인",
                    systemImage: "arrow.clockwise",
                    isDisabled: settings.validationState == .checking
                ) {
                    checkHealth()
                }
            }

            SettingsDivider()

            SettingsRow(title: "서버 설정 초기화", detail: "저장된 서버 설정을 지우고 기본 서버로 다시 연결합니다.") {
                SettingsActionButton(title: "초기화", systemImage: "arrow.uturn.backward") {
                    settings.reset()
                    onApply()
                    checkHealth()
                }
            }
        }
    }

    private var presetSection: some View {
        SettingsSection(title: "서버 선택") {
            VStack(spacing: KboSpacingToken.small) {
                ForEach(settings.selectablePresets) { preset in
                    BackendPresetRow(settings: settings, preset: preset)
                }

                KboPrimaryActionButton(title: "선택한 서버 적용", systemImage: "checkmark.circle.fill") {
                    applySettings()
                }
            }
            .padding(.vertical, KboSpacingToken.medium)
        }
    }

    private var failureMessage: String? {
        guard case .unavailable(let message) = settings.validationState else { return nil }
        return message
    }

    @ViewBuilder
    private var connectionStatus: some View {
        switch settings.validationState {
        case .idle:
            SettingsValueText(text: "확인 전")
        case .checking:
            ProgressView()
                .controlSize(.small)
        case .available:
            SettingsStatusText(
                text: "연결됨",
                systemImage: "checkmark.circle.fill",
                color: KboSemanticColorToken.success
            )
        case .unavailable:
            SettingsStatusText(
                text: "연결 안 됨",
                systemImage: "xmark.circle.fill",
                color: KboSemanticColorToken.danger
            )
        }
    }

    private func checkHealth() {
        Task {
            await settings.checkHealth()
        }
    }

    private func applySettings() {
        if settings.save() {
            onApply()
            checkHealth()
        }
    }
}
