import SwiftUI
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

public struct GameDetailView: View {
    @ObservedObject private var viewModel: GameDetailViewModel

    /// Field state the game model does not carry yet (weather, fielder names). Set by previews and tests.
    var extras: LiveBallparkExtras = .none

    public init(viewModel: GameDetailViewModel) {
        _viewModel = ObservedObject(wrappedValue: viewModel)
    }

    public var body: some View {
        Group {
            switch viewModel.state {
            case .idle:
                loadingView
            case .loading where viewModel.game == nil:
                loadingView
            case .failed(let message) where viewModel.game == nil:
                failureView(message: message)
            default:
                contentView
            }
        }
        .background(backgroundView)
        .navigationTitle("경기 상세")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("새로고침") {
                    Task {
                        await viewModel.refresh()
                    }
                }
                .disabled(viewModel.isLoading)
            }
        }
        .task {
            await viewModel.loadIfNeeded()
            await viewModel.refreshUntilFinished()
        }
    }

    @ViewBuilder
    private var contentView: some View {
        if let game = viewModel.game {
            ScrollView {
                detailStack(game: game)
            }
            .refreshable {
                await viewModel.refresh()
            }
        } else {
            failureView(message: "경기 정보를 찾지 못했습니다.")
        }
    }

    /// The scrolling content on its own, so tests can render it without the scroll view.
    @ViewBuilder
    var snapshotContent: some View {
        if let game = viewModel.game {
            detailStack(game: game)
        }
    }

    private func detailStack(game: Game) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            topLine(game: game)

            if viewModel.isShowingStaleGame {
                staleNotice
            }

            switch game.status {
            case .scheduled:
                scheduledAnalysisView(game: game)
            case .live:
                liveBallparkView(game: game)
            case .final:
                finalScoreboardView(game: game)
            case .delayed, .cancelled, .unknown:
                unavailableView(game: game)
            }

            gameInfoGrid(game: game)
        }
        .padding(20)
    }

    private var loadingView: some View {
        ProgressView("경기 상세를 불러오는 중입니다.")
            .tint(KboColorToken.statusScheduled)
    }

    private var staleNotice: some View {
        Label(staleNoticeText, systemImage: "exclamationmark.triangle.fill")
            .font(KboTypographyToken.caption)
            .foregroundStyle(KboColorToken.warning)
    }

    private var staleNoticeText: String {
        guard let lastUpdatedAt = viewModel.lastUpdatedAt else { return "갱신 지연" }
        return "갱신 지연 · 마지막 갱신 \(Self.lastUpdatedFormatter.string(from: lastUpdatedAt))"
    }

    private static let lastUpdatedFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    private func topLine(game: Game) -> some View {
        HStack(spacing: 8) {
            Rectangle()
                .fill(statusColor(for: game))
                .frame(width: 7, height: 7)

            Text(chipText(for: game))
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(KboTheme.primaryText)

            Text(topLineDetail(for: game))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(KboTheme.secondaryText)

            Spacer()
        }
    }

    private func topLineDetail(for game: Game) -> String {
        [formattedDate(game.date), startTimeText(for: game), game.venue]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private func scheduledAnalysisView(game: Game) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(spacing: 0) {
                LiveBallparkHero(game: game)
                PregameBoard(game: game)
            }
            .clipShape(RoundedRectangle(cornerRadius: LiveBallparkStyle.blockRadius, style: .continuous))

            let hasOutlook = game.analysis?.awaySummary != nil || game.analysis?.homeSummary != nil
            if hasOutlook {
                HStack(alignment: .top, spacing: 24) {
                    RuledTextSection(title: "\(game.awayTeam.name) 전망", text: game.analysis?.awaySummary)
                    // The origin note is shown once, on the trailing column.
                    RuledTextSection(
                        title: "\(game.homeTeam.name) 전망",
                        text: game.analysis?.homeSummary,
                        note: AnalysisOriginNote.text(for: game.analysis)
                    )
                }
            }

            if let lineup = game.lineupPreview, lineup.away.isEmpty == false || lineup.home.isEmpty == false {
                HStack(alignment: .top, spacing: 24) {
                    RuledListSection(title: "\(game.awayTeam.name) 예상 상위 타선", items: lineup.away, startsAtOne: true)
                    RuledListSection(title: "\(game.homeTeam.name) 예상 상위 타선", items: lineup.home, startsAtOne: true)
                }
            }

            // With no outlook columns above, the key points carry the origin note instead.
            keyPointSection(
                points: game.analysis?.keyPoints ?? [],
                note: hasOutlook ? nil : AnalysisOriginNote.text(for: game.analysis)
            )
        }
    }

    private func liveBallparkView(game: Game) -> some View {
        LiveBallparkView(game: game, extras: extras)
    }

    private func finalScoreboardView(game: Game) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(spacing: 0) {
                LiveBallparkHero(game: game)
                LiveLinescoreBoard(game: game)
            }
            .clipShape(RoundedRectangle(cornerRadius: LiveBallparkStyle.blockRadius, style: .continuous))

            HStack(alignment: .top, spacing: 24) {
                RuledKeyValueSection(title: "투수 기록", rows: pitcherDecisionRows(for: game))
                RuledKeyValueSection(title: "시즌 전적", rows: [
                    (game.awayTeam.name, recordText(game.teamRecords?.away)),
                    (game.homeTeam.name, recordText(game.teamRecords?.home))
                ])
            }

            keyPointSection(points: game.analysis?.keyPoints ?? [])

            if let playLog = game.playLog, playLog.plays.isEmpty == false {
                PlayLogSection(game: game, playLog: playLog)
            }
        }
    }

    private func unavailableView(game: Game) -> some View {
        VStack(spacing: 0) {
            LiveBallparkHero(game: game)
        }
        .clipShape(RoundedRectangle(cornerRadius: LiveBallparkStyle.blockRadius, style: .continuous))
    }

    private func gameInfoGrid(game: Game) -> some View {
        HStack(alignment: .top, spacing: 24) {
            RuledKeyValueSection(title: "경기 정보", rows: [
                ("경기일", formattedDate(game.date)),
                ("시간", startTimeText(for: game) ?? "-"),
                ("구장", game.venue ?? "-")
            ])
            RuledKeyValueSection(title: "중계", rows: [
                ("상태", statusText(for: game)),
                ("채널", broadcastText(for: game))
            ])
        }
    }

    @ViewBuilder
    private func keyPointSection(points: [String], note: String? = nil) -> some View {
        if points.isEmpty == false {
            RuledListSection(title: "체크 포인트", items: points, startsAtOne: true, note: note)
        }
    }

    private func pitcherDecisionRows(for game: Game) -> [(String, String)] {
        let decisions = game.pitcherDecisions
        let rows = [
            decisions?.win.map { ("승", $0) },
            decisions?.loss.map { ("패", $0) },
            decisions?.save.map { ("세", $0) }
        ].compactMap { $0 }
        return rows.isEmpty ? [("승패", "-")] : rows
    }

    private func failureView(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(KboColorToken.warning)
            Text(message)
                .font(KboTypographyToken.body)
                .foregroundStyle(KboTheme.primaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }

    private var backgroundView: some View {
        ZStack {
            appBackgroundGradient

            if let game = viewModel.game {
                TeamMatchupGradient.pageTint(
                    awayTeamID: game.awayTeam.id,
                    homeTeamID: game.homeTeam.id
                )
            }
        }
        .ignoresSafeArea()
    }

    private var appBackgroundGradient: LinearGradient {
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

    private func formattedDate(_ value: String) -> String {
        KboDisplayDateFormatter.fullDate(value)
    }

    private func statusText(for game: Game) -> String {
        GameProjectionFormatter.menuBarSecondaryText(for: game)
        ?? GameProjectionFormatter.inningText(for: game)
        ?? chipText(for: game)
    }

    private func chipText(for game: Game) -> String {
        switch game.status {
        case .scheduled:
            return "예정"
        case .live:
            return "진행중"
        case .final:
            return "종료"
        case .delayed:
            return "지연"
        case .cancelled:
            return "취소"
        case .unknown:
            return "확인중"
        }
    }

    private func statusColor(for game: Game) -> Color {
        switch game.status {
        case .scheduled:
            return KboColorToken.statusScheduled
        case .live:
            return KboColorToken.statusLive
        case .final:
            return KboColorToken.statusFinal
        case .delayed:
            return KboColorToken.statusDelayed
        case .cancelled, .unknown:
            return KboTheme.secondaryText
        }
    }

    private func startTimeText(for game: Game) -> String? {
        guard let startTime = game.startTime else { return nil }
        // Always Korean time in 24-hour form, whatever the Mac's region and clock settings are.
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: startTime)
    }

    private func broadcastText(for game: Game) -> String {
        game.broadcastChannels.isEmpty ? "-" : game.broadcastChannels.joined(separator: ", ")
    }

    private func recordText(_ record: TeamRecordSummary?) -> String {
        guard let record else { return "-" }
        var parts = ["\(record.wins)승 \(record.losses)패 \(record.draws)무"]
        if let rank = record.rank {
            parts.append("\(rank)위")
        }
        if let streak = record.streak {
            parts.append(streak)
        }
        return parts.joined(separator: " · ")
    }
}
