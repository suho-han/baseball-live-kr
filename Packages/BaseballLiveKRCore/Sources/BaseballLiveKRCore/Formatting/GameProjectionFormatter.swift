import Foundation

public enum GameProjectionFormatter {
    public static func inningText(for game: Game) -> String? {
        switch game.status {
        case .scheduled:
            if let startTime = game.startTime {
                return "\(DateFormatter.kboStartTime.string(from: startTime)) 예정"
            }
            return "예정"
        case .live:
            guard let inning = game.inning else {
                return "LIVE"
            }
            return "\(inning.number)회\(inning.half.koreanLabel)"
        case .final:
            return "종료"
        case .delayed:
            return "지연"
        case .cancelled:
            return "취소"
        case .unknown:
            return nil
        }
    }

    /// Score shown next to the menu bar icon, or `nil` while there is no score yet.
    public static func menuBarScoreText(for game: Game) -> String? {
        switch game.status {
        case .live, .final:
            return scoreLine(for: game)
        case .scheduled, .delayed, .cancelled, .unknown:
            return nil
        }
    }

    public static func menuBarSecondaryText(for game: Game) -> String? {
        let inningText = inningText(for: game)
        let outsText = game.status == .live ? outCountText(for: game.count?.outs) : nil

        let parts = [statusLabelText(for: game.status), inningText, outsText]
            .compactMap { $0 }
            .filter { $0.isEmpty == false }
            .reduce(into: [String]()) { partialResult, part in
                if partialResult.contains(part) == false {
                    partialResult.append(part)
                }
            }

        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    public static func menuBarTeamDetails(for game: Game) -> (away: String?, home: String?) {
        switch game.status {
        case .scheduled:
            return (
                away: trimmedName(game.probablePitchers.away.name),
                home: trimmedName(game.probablePitchers.home.name)
            )
        case .live:
            guard
                let inning = game.inning,
                let batter = trimmedName(game.current?.batter),
                let pitcher = trimmedName(game.current?.pitcher)
            else {
                return (away: nil, home: nil)
            }

            switch inning.half {
            case .top:
                return (away: batterDetail(batter), home: pitcherDetail(pitcher))
            case .bottom:
                return (away: pitcherDetail(pitcher), home: batterDetail(batter))
            }
        case .final:
            guard
                game.score.away != game.score.home,
                let win = trimmedName(game.pitcherDecisions?.win),
                let loss = trimmedName(game.pitcherDecisions?.loss)
            else {
                return (away: nil, home: nil)
            }

            if game.score.away > game.score.home {
                return (away: winningPitcherDetail(win), home: losingPitcherDetail(loss))
            }
            return (away: losingPitcherDetail(loss), home: winningPitcherDetail(win))
        case .delayed, .cancelled, .unknown:
            return (away: nil, home: nil)
        }
    }

    public static func shortRecentPlay(_ text: String?, limit: Int) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), trimmed.isEmpty == false else {
            return nil
        }

        guard trimmed.count > limit else {
            return trimmed
        }

        return String(trimmed.prefix(max(limit - 1, 0))) + "…"
    }

    public static func scoreLine(for game: Game) -> String {
        "\(game.awayTeam.name) \(game.score.away):\(game.score.home) \(game.homeTeam.name)"
    }

    public static func outCountText(for outs: Int?) -> String? {
        guard let outs else { return nil }
        return "\(outs)사"
    }

    public static func statusLabelText(for status: GameStatus) -> String? {
        switch status {
        case .scheduled:
            return nil
        case .live:
            return "LIVE"
        case .final:
            return "FINAL"
        case .delayed:
            return "지연"
        case .cancelled:
            return "취소"
        case .unknown:
            return nil
        }
    }

    /// "타율 .312 · 12홈런 · 48타점 · OPS .889"; nil when the line has nothing to show.
    public static func seasonLine(for season: BatterSeason?) -> String? {
        guard let season else { return nil }
        let parts = [
            season.avg.map { "타율 \(rate($0))" },
            season.homeRuns.map { "\($0)홈런" },
            season.rbi.map { "\($0)타점" },
            season.ops.map { "OPS \(rate($0))" }
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// "5승 4패 · ERA 3.41 · WHIP 1.18 · 52⅓이닝 · 61K"; nil when the line has nothing to show.
    /// Pass `includesRates: false` next to a board that already shows ERA and WHIP.
    public static func seasonLine(for season: PitcherSeason?, includesRates: Bool = true) -> String? {
        guard let season else { return nil }
        var record: String?
        if let wins = season.wins, let losses = season.losses {
            record = "\(wins)승 \(losses)패"
            if let saves = season.saves, saves > 0 { record! += " \(saves)세" }
            if let holds = season.holds, holds > 0 { record! += " \(holds)홀드" }
        }
        let parts = [
            record,
            (includesRates ? season.era : nil).map { "ERA \(String(format: "%.2f", $0))" },
            (includesRates ? season.whip : nil).map { "WHIP \(String(format: "%.2f", $0))" },
            season.inningsPitchedOuts.map { "\(inningsText(outs: $0))이닝" },
            season.strikeouts.map { "\($0)K" }
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// "K/9 9.6 · BB/9 2.1 · 피OPS .640"; nil when none of the three is known.
    public static func rateLine(for season: PitcherSeason?) -> String? {
        guard let season else { return nil }
        let parts = [
            season.strikeoutsPerNine.map { "K/9 \(String(format: "%.1f", $0))" },
            season.walksPerNine.map { "BB/9 \(String(format: "%.1f", $0))" },
            season.opponentOps.map { "피OPS \(rate($0))" }
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// "5타석 4타수 2안타 1홈런 · .500". The plate appearances always lead because samples are small.
    public static func matchupLine(for record: MatchupRecord?) -> String? {
        guard let record, record.plateAppearances > 0 else { return nil }
        var parts = ["\(record.plateAppearances)타석 \(record.atBats)타수 \(record.hits)안타"]
        if record.homeRuns > 0 { parts[0] += " \(record.homeRuns)홈런" }
        if record.walks > 0 { parts[0] += " \(record.walks)볼넷" }
        if record.strikeouts > 0 { parts[0] += " \(record.strikeouts)삼진" }
        if let avg = record.avg { parts.append(rate(avg)) }
        return parts.joined(separator: " · ")
    }

    /// "2026.4.1 ~ 2026.6.12 · 3경기": which stored games the record covers.
    public static func matchupPeriod(for record: MatchupRecord) -> String? {
        let from = record.from.flatMap(shortDate)
        let to = record.to.flatMap(shortDate)
        let days = from == to ? [from] : [from, to]
        let parts = [days.compactMap { $0 }.joined(separator: " ~ "), record.games.map { "\($0)경기" } ?? ""]
            .filter { $0.isEmpty == false }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// "20260612" is "2026.6.12".
    public static func shortDate(_ value: String) -> String? {
        guard value.count == 8, let month = Int(value.dropFirst(4).prefix(2)), let day = Int(value.suffix(2)) else { return nil }
        return "\(value.prefix(4)).\(month).\(day)"
    }

    /// "득점권 .345 (시즌 .287)".
    public static func scoringPositionLine(for note: ScoringPositionNote?) -> String? {
        guard let note else { return nil }
        if let seasonAvg = note.seasonAvg {
            return "득점권 \(rate(note.avg)) (시즌 \(rate(seasonAvg)))"
        }
        return "득점권 \(rate(note.avg))"
    }

    /// 157 outs is "52⅓".
    public static func inningsText(outs: Int) -> String {
        let whole = outs / 3
        switch outs % 3 {
        case 1: return "\(whole)⅓"
        case 2: return "\(whole)⅔"
        default: return "\(whole)"
        }
    }

    /// "6.12 기준" when the numbers were collected before the game's day; nil when they are current.
    public static func staleStatNote(asOf: String?, gameDate: String) -> String? {
        guard let asOf else { return nil }
        let digits = asOf.filter(\.isNumber)
        guard digits.count >= 8 else { return nil }
        let day = String(digits.prefix(8))
        guard day < gameDate, let month = Int(day.dropFirst(4).prefix(2)), let date = Int(day.suffix(2)) else { return nil }
        return "\(month).\(date) 기준"
    }

    /// Batting rates drop the leading zero: 0.312 is ".312", 1.021 stays "1.021".
    public static func rate(_ value: Double) -> String {
        let text = String(format: "%.3f", value)
        return text.hasPrefix("0") ? String(text.dropFirst()) : text
    }

    private static func batterDetail(_ name: String) -> String {
        "타자 \(name)"
    }

    private static func pitcherDetail(_ name: String) -> String {
        "P \(name)"
    }

    private static func winningPitcherDetail(_ name: String) -> String {
        "승 \(name)"
    }

    private static func losingPitcherDetail(_ name: String) -> String {
        "패 \(name)"
    }

    private static func trimmedName(_ name: String?) -> String? {
        guard let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines), trimmed.isEmpty == false else {
            return nil
        }
        return trimmed
    }
}

private extension InningHalf {
    var koreanLabel: String {
        switch self {
        case .top:
            return "초"
        case .bottom:
            return "말"
        }
    }
}

private extension DateFormatter {
    static let kboStartTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}
