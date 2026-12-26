import SwiftUI
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

/// Pregame table attached under the ballpark: season record and probable starter per team.
struct PregameBoard: View {
    let game: Game

    private enum Column {
        static let rank: CGFloat = 40
        static let record: CGFloat = 104
        static let streak: CGFloat = 44
        static let winLoss: CGFloat = 54
        static let rate: CGFloat = 48
    }

    var body: some View {
        VStack(spacing: 0) {
            row(
                team: nil,
                record: nil,
                pitcher: nil,
                isHeader: true
            )
            Rectangle()
                .fill(LiveBallparkStyle.boardRule)
                .frame(height: 1)
            row(team: game.awayTeam, record: game.teamRecords?.away, pitcher: game.probablePitchers.away, isHeader: false)
            row(team: game.homeTeam, record: game.teamRecords?.home, pitcher: game.probablePitchers.home, isHeader: false)
        }
        .padding(.vertical, 6)
        .padding(.trailing, 8)
        .background(LiveBallparkStyle.board)
    }

    private func row(team: Team?, record: TeamRecordSummary?, pitcher: ProbablePitcher?, isHeader: Bool) -> some View {
        HStack(spacing: 0) {
            HStack(spacing: 7) {
                Rectangle()
                    .fill(team == nil ? Color.clear : LiveBallparkStyle.boardAccent(for: team))
                    .frame(width: 4, height: 14)
                Text(team?.name ?? "")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LiveBallparkStyle.boardText)
                    .lineLimit(1)
            }
            .frame(width: 76, alignment: .leading)
            .padding(.leading, 12)

            cell(isHeader ? "순위" : record?.rank.map { "\($0)" } ?? "-", width: Column.rank, isHeader: isHeader)
            cell(isHeader ? "시즌" : recordText(record), width: Column.record, isHeader: isHeader)
            cell(isHeader ? "연속" : record?.streak ?? "-", width: Column.streak, isHeader: isHeader, isKorean: true)

            Rectangle()
                .fill(LiveBallparkStyle.boardRule)
                .frame(width: 1, height: isHeader ? 20 : 26)
                .padding(.horizontal, 8)

            Text(isHeader ? "선발" : pitcher?.name ?? "미정")
                .font(isHeader ? LiveBallparkStyle.label(10) : .system(size: 14, weight: .bold))
                .foregroundStyle(isHeader ? LiveBallparkStyle.boardSecondaryText : LiveBallparkStyle.boardText)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 4)

            cell(isHeader ? "승-패" : winLossText(pitcher?.record), width: Column.winLoss, isHeader: isHeader)
            cell(isHeader ? "ERA" : decimalText(pitcher?.record?.era), width: Column.rate, isHeader: isHeader)
            cell(isHeader ? "WHIP" : decimalText(pitcher?.record?.whip), width: Column.rate, isHeader: isHeader)
        }
        .frame(height: isHeader ? 20 : 30)
    }

    private func cell(_ text: String, width: CGFloat, isHeader: Bool, isKorean: Bool = false) -> some View {
        Text(text)
            .font(
                isHeader
                    ? LiveBallparkStyle.label(10)
                    : (isKorean ? .system(size: 13, weight: .medium) : LiveBallparkStyle.condensed(15, .medium))
            )
            .monospacedDigit()
            .foregroundStyle(isHeader ? LiveBallparkStyle.boardSecondaryText : LiveBallparkStyle.boardText)
            .lineLimit(1)
            .frame(width: width)
    }

    private func recordText(_ record: TeamRecordSummary?) -> String {
        guard let record else { return "-" }
        return "\(record.wins)-\(record.losses)-\(record.draws)"
    }

    private func winLossText(_ record: PitcherSeasonSummary?) -> String {
        guard let wins = record?.wins, let losses = record?.losses else { return "-" }
        return "\(wins)-\(losses)"
    }

    private func decimalText(_ value: Double?) -> String {
        value.map { String(format: "%.2f", $0) } ?? "-"
    }
}

/// Label and value rows under a ruled header.
struct RuledKeyValueSection: View {
    let title: String
    let rows: [(String, String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RuledSectionHeader(title: title)
                .padding(.bottom, 3)

            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    RuledHairline()
                }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(row.0)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(KboTheme.secondaryText)
                        .frame(width: 56, alignment: .leading)
                    Text(row.1)
                        .font(.system(size: 14, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(KboTheme.primaryText)
                        .lineLimit(1)
                        .textSelection(.enabled)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 9)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Numbered rows under a ruled header.
struct RuledListSection: View {
    let title: String
    let items: [String]
    let startsAtOne: Bool
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RuledSectionHeader(title: title, note: note)
                .padding(.bottom, 3)

            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 {
                    RuledHairline()
                }
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(String(format: "%02d", index + (startsAtOne ? 1 : 0)))
                        .font(LiveBallparkStyle.condensed(12, .bold))
                        .monospacedDigit()
                        .foregroundStyle(KboTheme.secondaryText)
                    Text(item)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(KboTheme.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 9)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A paragraph under a ruled header.
struct RuledTextSection: View {
    let title: String
    let text: String?
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RuledSectionHeader(title: title, note: note)

            Text(text ?? "-")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(KboTheme.primaryText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 11)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
