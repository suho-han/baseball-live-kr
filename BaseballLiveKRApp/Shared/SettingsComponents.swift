import SwiftUI
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

struct SettingsPage<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KboSpacingToken.xLarge) {
                content
            }
            .padding(KboSpacingToken.large)
        }
        .background(SettingsBackground())
    }
}

struct SettingsBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                KboColorToken.appBackgroundTop,
                KboColorToken.appBackgroundPrimary,
                KboColorToken.appBackgroundSecondary
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct SettingsSection<Content: View>: View {
    let title: String
    var footer: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: KboSpacingToken.small) {
            Text(title)
                .font(KboTypographyToken.footnote)
                .foregroundStyle(KboTheme.secondaryText)
                .padding(.horizontal, KboSpacingToken.xSmall)
                .accessibilityAddTraits(.isHeader)

            KboGlassPanel(style: .card, cornerRadius: KboRadiusToken.large) {
                VStack(spacing: 0) {
                    content
                }
                .padding(.horizontal, KboSpacingToken.large)
                .padding(.vertical, KboSpacingToken.xSmall)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let footer {
                Text(footer)
                    .font(KboTypographyToken.caption)
                    .foregroundStyle(KboTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, KboSpacingToken.xSmall)
            }
        }
    }
}

struct SettingsRow<Accessory: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: KboSpacingToken.medium) {
            VStack(alignment: .leading, spacing: KboSpacingToken.xSmall) {
                Text(title)
                    .font(KboTypographyToken.body)
                    .foregroundStyle(KboTheme.primaryText)

                if let detail {
                    Text(detail)
                        .font(KboTypographyToken.caption)
                        .foregroundStyle(KboTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: KboSpacingToken.small)

            accessory
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.vertical, KboSpacingToken.xSmall)
    }
}

struct SettingsDivider: View {
    var body: some View {
        Divider()
            .overlay(KboSurfaceToken.glassBorder.opacity(0.6))
    }
}

struct SettingsValueText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(KboTypographyToken.footnote)
            .foregroundStyle(KboTheme.secondaryText)
            .monospacedDigit()
    }
}

struct SettingsStatusText: View {
    let text: String
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .foregroundStyle(color)
                .accessibilityHidden(true)

            Text(text)
                .foregroundStyle(KboTheme.primaryText)
        }
        .font(KboTypographyToken.footnote)
    }
}

struct SettingsActionButton: View {
    let title: String
    let systemImage: String
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .accessibilityHidden(true)

                Text(title)
                    .lineLimit(1)
            }
            .font(KboTypographyToken.footnote)
            .foregroundStyle(KboTheme.primaryText)
            .padding(.horizontal, KboSpacingToken.medium)
            .frame(minHeight: 32)
            .background(KboSurfaceToken.glassControl)
            .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous)
                    .stroke(KboSurfaceToken.glassBorder.opacity(0.7), lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.5 : 1)
    }
}
