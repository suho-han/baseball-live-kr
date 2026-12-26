import SwiftUI
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

/// Play-by-play grouped by half-inning, newest first. The two most recent half-innings start open.
struct PlayLogSection: View {
    let game: Game
    let playLog: PlayLog

    static let initiallyExpandedSections = 2

    /// Half-innings the reader opened or closed by hand, keyed by `sectionKey`.
    @State private var sectionOverrides: [String: Bool] = [:]
    @State private var expandedPlays: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RuledSectionHeader(title: "최근 플레이")
                .padding(.bottom, 3)

            let sections = playLog.sections
            ForEach(Array(sections.enumerated()), id: \.offset) { index, section in
                if index > 0 {
                    RuledHairline()
                }
                sectionView(section, index: index)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Half-inning

    @ViewBuilder
    private func sectionView(_ section: PlaySection, index: Int) -> some View {
        let key = Self.sectionKey(section, index: index)
        let isExpanded = sectionOverrides[key] ?? (index < Self.initiallyExpandedSections)

        Button {
            sectionOverrides[key] = !isExpanded
        } label: {
            HStack(spacing: 8) {
                Rectangle()
                    .fill(battingTeam(in: section).map { LiveBallparkStyle.pageAccent(for: $0) } ?? Color.clear)
                    .frame(width: 4, height: 13)

                Text(Self.title(for: section, in: game))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(KboTheme.primaryText)

                if let scoringText = Self.scoringText(for: section, in: game) {
                    Text(scoringText)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(KboColorToken.warning)
                }

                Spacer(minLength: 0)

                Text("\(section.plays.count)")
                    .font(LiveBallparkStyle.condensed(12, .bold))
                    .monospacedDigit()
                    .foregroundStyle(KboTheme.secondaryText)

                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(KboTheme.secondaryText)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.title(for: section, in: game))
        .accessibilityValue(isExpanded ? "펼침" : "접힘")

        if isExpanded {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(section.plays) { play in
                    playRow(play)
                }
            }
            .padding(.bottom, 6)
        }
    }

    // MARK: Play

    @ViewBuilder
    private func playRow(_ play: Play) -> some View {
        switch play.kind {
        case .substitution:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("교체")
                    .font(.system(size: 11, weight: .medium))
                    .frame(width: 58, alignment: .leading)
                Text(play.result)
                    .font(.system(size: 12, weight: .regular))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(KboColorToken.textMuted)
            .padding(.leading, 12)
            .padding(.vertical, 5)
        case .baserunning:
            // Steals, wild pitches and the like: no batter, the sentence says it all.
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("주루")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(KboTheme.secondaryText)
                    .frame(width: 58, alignment: .leading)
                Text(play.result)
                    .font(.system(size: 13, weight: play.isScoring ? .bold : .regular))
                    .foregroundStyle(KboTheme.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if play.isScoring {
                    Text("득점")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(KboColorToken.warning)
                }
            }
            .padding(.leading, 12)
            .padding(.vertical, 6)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(play.isScoring ? KboColorToken.warning : Color.clear)
                    .frame(width: 2)
                    .padding(.vertical, 4)
            }
        case .atBat:
            atBatRow(play)
        }
    }

    private func atBatRow(_ play: Play) -> some View {
        let hasMore = play.detail != nil || play.runners.contains { $0.scored == false }
        let isExpanded = expandedPlays.contains(play.id)
        let scorers = play.runners.filter(\.scored).map(\.name)

        return VStack(alignment: .leading, spacing: 4) {
            Button {
                guard hasMore else { return }
                if isExpanded {
                    expandedPlays.remove(play.id)
                } else {
                    expandedPlays.insert(play.id)
                }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(play.batter ?? "-")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(KboTheme.primaryText)
                        .lineLimit(1)
                        .frame(width: 58, alignment: .leading)

                    Text(play.result)
                        .font(.system(size: 13, weight: play.isScoring ? .bold : .regular))
                        .foregroundStyle(KboTheme.primaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    if play.isScoring {
                        Text("득점")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(KboColorToken.warning)
                    }

                    Spacer(minLength: 0)

                    if hasMore {
                        Image(systemName: isExpanded ? "minus" : "plus")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(KboTheme.secondaryText)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if scorers.isEmpty == false {
                Text("홈인 " + scorers.joined(separator: ", "))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(KboColorToken.warning)
                    .padding(.leading, 66)
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 3) {
                    if let detail = play.detail {
                        Text(detail)
                    }
                    ForEach(Array(play.runners.filter { $0.scored == false }.enumerated()), id: \.offset) { _, runner in
                        Text("\(runner.fromBase.map { "\($0)루 " } ?? "")\(runner.name) \(runner.text)")
                    }
                }
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(KboTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 66)
            }
        }
        .padding(.leading, 12)
        .padding(.vertical, 6)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(play.isScoring ? KboColorToken.warning : Color.clear)
                .frame(width: 2)
                .padding(.vertical, 4)
        }
    }

    // MARK: Text

    static func sectionKey(_ section: PlaySection, index: Int) -> String {
        guard let inning = section.inning else { return "unknown-\(index)" }
        return "\(inning.number)-\(inning.half.rawValue)"
    }

    /// "8회말 KIA 공격"
    static func title(for section: PlaySection, in game: Game) -> String {
        guard let inning = section.inning else { return "이닝 정보 없음" }
        let half = inning.half == .top ? "초" : "말"
        let team = inning.half == .top ? game.awayTeam.name : game.homeTeam.name
        return "\(inning.number)회\(half) \(team) 공격"
    }

    /// "득점 4" from the linescore. One play can score several runners, so plays are never counted as runs;
    /// without a linescore total the badge has no number.
    static func scoringText(for section: PlaySection, in game: Game) -> String? {
        if let inning = section.inning,
           let score = game.boxScore?.linescore.first(where: { $0.inning == inning.number }),
           let runs = inning.half == .top ? score.away : score.home,
           runs > 0 {
            return "득점 \(runs)"
        }
        return section.plays.contains(where: \.isScoring) ? "득점" : nil
    }

    private func battingTeam(in section: PlaySection) -> Team? {
        guard let inning = section.inning else { return nil }
        return inning.half == .top ? game.awayTeam : game.homeTeam
    }
}
