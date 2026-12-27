import SwiftUI
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

/// The batter's stored results against the pitcher now on the mound: totals, then the latest results.
struct MatchupHistorySection: View {
    let record: MatchupRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RuledSectionHeader(title: "상대 전적", note: GameProjectionFormatter.matchupPeriod(for: record))

            if let line = GameProjectionFormatter.matchupLine(for: record) {
                Text(line)
                    .font(.system(size: 14, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(KboTheme.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 10)
            }

            ForEach(Array(record.recent.enumerated()), id: \.offset) { _, result in
                RuledHairline()
                resultRow(result)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func resultRow(_ result: MatchupPlateAppearance) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(GameProjectionFormatter.shortDate(result.date) ?? result.date)
                .frame(width: 66, alignment: .leading)
                .foregroundStyle(KboTheme.secondaryText)
            Text("\(result.inning.number)회\(result.inning.half == .top ? "초" : "말")")
                .frame(width: 34, alignment: .leading)
                .foregroundStyle(KboTheme.secondaryText)
            Text(result.text)
                .foregroundStyle(KboTheme.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.system(size: 12, weight: .medium))
        .monospacedDigit()
        .padding(.vertical, 7)
        .accessibilityElement(children: .combine)
    }
}
