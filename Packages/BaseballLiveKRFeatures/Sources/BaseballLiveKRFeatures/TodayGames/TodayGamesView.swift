import SwiftUI
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

public enum LiveActivityControlState: Equatable {
    case unavailable
    case start
    case stop
}

public struct TodayGamesView: View {
    public enum Layout {
        public static let contentHorizontalPadding: CGFloat = 20
        public static let leagueCardMinimumWidth: CGFloat = 184
        public static let leagueGridSpacing: CGFloat = 12
        public static let leagueGridColumnCount = 5
        public static let leagueSectionWidth = leagueCardMinimumWidth * CGFloat(leagueGridColumnCount)
            + leagueGridSpacing * CGFloat(leagueGridColumnCount - 1)
        public static let minimumWindowWidth = leagueSectionWidth + contentHorizontalPadding * 2

        static let standingsTableWidth: CGFloat = 774
        static let commandBarWidth = standingsTableWidth
        static let favoriteInfoWidth: CGFloat = 220
        static let favoriteColumnSpacing: CGFloat = 16
        static let featuredGameWidth: CGFloat = standingsTableWidth - favoriteInfoWidth - favoriteColumnSpacing
        static let favoriteBlockMinimumHeight: CGFloat = 270
    }

    @ObservedObject private var viewModel: TodayGamesViewModel
    @State private var selectedGame: Game?
    @State private var isRefreshing = false
    @Environment(\.kboFontScale) private var fontScale
    private let onOpenSettings: (() -> Void)?
    private let onSelectTeam: (() -> Void)?
    private let liveActivityState: ((Game) -> LiveActivityControlState)?
    private let onToggleLiveActivity: ((Game) -> Void)?

    public init(
        viewModel: TodayGamesViewModel,
        onOpenSettings: (() -> Void)? = nil,
        onSelectTeam: (() -> Void)? = nil,
        liveActivityState: ((Game) -> LiveActivityControlState)? = nil,
        onToggleLiveActivity: ((Game) -> Void)? = nil
    ) {
        _viewModel = ObservedObject(wrappedValue: viewModel)
        self.onOpenSettings = onOpenSettings
        self.onSelectTeam = onSelectTeam
        self.liveActivityState = liveActivityState
        self.onToggleLiveActivity = onToggleLiveActivity
    }

    public var body: some View {
        NavigationStack {
            content
                .background(backgroundView)
                .navigationTitle(BaseballLiveKREnvironment.appDisplayName)
#if os(iOS)
                .toolbarBackground(.hidden, for: .navigationBar)
#endif
                .navigationDestination(item: $selectedGame) { game in
                    GameDetailScreen(parentViewModel: viewModel, game: game)
                }
        }
        .task {
            await viewModel.loadIfNeeded()
        }
    }

    @ViewBuilder
    private var content: some View {
        Group {
            switch viewModel.state {
            case .idle where viewModel.games.isEmpty:
                loadingView
            case .loading where viewModel.games.isEmpty && viewModel.standings.isEmpty:
                loadingView
            case .failed(let message) where viewModel.games.isEmpty && viewModel.standings.isEmpty:
                failureView(message: message)
            default:
                GeometryReader { proxy in
                    let availableWidth = contentWidth(for: proxy.size.width)
                    let sectionWidth = sectionWidth(for: availableWidth)
                    let standingsWidth = standingsBlockWidth(for: availableWidth)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 24) {
                            commandBar(width: standingsWidth)
                            gamesFailureBanner
                            favoriteSection(availableWidth: availableWidth)
                                .padding(.bottom, 8)
                            standingsSection(availableWidth: availableWidth)
                            leagueSection(sectionWidth: sectionWidth)
                        }
                        .frame(width: sectionWidth, alignment: .leading)
                        .padding(.horizontal, Layout.contentHorizontalPadding)
                        .padding(.vertical, 24)
                    }
                    .refreshable {
                        await viewModel.refresh()
                    }
                }
            }
        }
    }

    private var isUpdating: Bool {
        viewModel.isLoading || isRefreshing
    }

    private func refresh() {
        guard isRefreshing == false else { return }
        isRefreshing = true

        Task {
            await viewModel.refresh()
            isRefreshing = false
        }
    }

    private func commandBar(width: CGFloat) -> some View {
        KboCommandBar(
            title: BaseballLiveKREnvironment.appDisplayName,
            subtitle: commandBarSubtitle
        ) {
            Image(systemName: "baseball.fill")
                .font(KboTypographyToken.system(size: 21, weight: .bold, scaledBy: fontScale))
                .foregroundStyle(KboSemanticColorToken.statusScheduled)
                .frame(width: 44, height: 44)
                .background(KboSemanticColorToken.statusScheduled.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.medium, style: .continuous))
        } actions: {
            HStack(spacing: 8) {
                Button {
                    refresh()
                } label: {
                    commandIcon(systemImage: isUpdating ? "arrow.clockwise.circle" : "arrow.clockwise", title: "새로고침")
                }
                .buttonStyle(.plain)
                .disabled(isUpdating)

                if let onOpenSettings {
                    Button {
                        onOpenSettings()
                    } label: {
                        commandIcon(systemImage: "gearshape.fill", title: "설정")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(width: width, alignment: .leading)
    }


    private func favoriteSection(availableWidth: CGFloat) -> some View {
        let sectionWidth = min(Layout.standingsTableWidth, availableWidth)

        return VStack(alignment: .leading, spacing: 14) {
            favoriteSectionHeader

            if viewModel.selectedTeam != nil || viewModel.favoriteGame != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Layout.favoriteColumnSpacing) {
                        favoriteInfoColumn
                            .frame(width: Layout.favoriteInfoWidth, alignment: .topLeading)
                            .frame(minHeight: Layout.favoriteBlockMinimumHeight, maxHeight: .infinity, alignment: .topLeading)

                        favoriteGameColumn
                            .frame(width: Layout.featuredGameWidth, alignment: .topLeading)
                            .frame(minHeight: Layout.favoriteBlockMinimumHeight, maxHeight: .infinity, alignment: .topLeading)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: Layout.standingsTableWidth, alignment: .leading)

                    VStack(alignment: .leading, spacing: 14) {
                        favoriteInfoColumn
                            .frame(maxWidth: sectionWidth, alignment: .leading)
                        favoriteGameColumn
                            .frame(maxWidth: sectionWidth, alignment: .leading)
                    }
                    .frame(maxWidth: sectionWidth, alignment: .leading)
                }
            } else {
                emptyFavoriteView
            }
        }
        .frame(width: sectionWidth, alignment: .leading)
    }

    @ViewBuilder
    private var favoriteInfoColumn: some View {
        if let selectedTeam = viewModel.selectedTeam {
            MyTeamSummaryCardView(
                team: selectedTeam,
                record: viewModel.selectedTeamRecord,
                game: viewModel.favoriteGame
            )
            .frame(maxHeight: .infinity)
        } else {
            emptyFavoriteView
        }
    }

    @ViewBuilder
    private var favoriteGameColumn: some View {
        if let game = viewModel.favoriteGame {
            VStack(spacing: 10) {
                Button {
                    selectedGame = game
                } label: {
                    FeaturedGameCardView(
                        game: game,
                        favoriteTeamID: viewModel.selectedTeamID
                    )
                    .frame(minHeight: Layout.favoriteBlockMinimumHeight, maxHeight: .infinity)
                }
                .buttonStyle(.plain)

                liveActivityButton(for: game)
            }
        } else {
            emptyFavoriteView
        }
    }

    private func leagueSection(sectionWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(title: "리그 전체", subtitle: "오늘 경기를 먼저, 진행 중인 경기부터 보여줍니다.")
            filterPicker

            if case let .failed(message) = viewModel.state, viewModel.games.isEmpty {
                gamesFailureView(message: message)
            } else if viewModel.isLoading, viewModel.games.isEmpty {
                gamesLoadingView
            } else if viewModel.leagueGames.isEmpty, viewModel.games.isEmpty == false {
                emptyView
            } else {
                LazyVStack(alignment: .leading, spacing: 22) {
                    ForEach(groupedLeagueGames) { section in
                        VStack(alignment: .leading, spacing: 12) {
                            dateSectionHeader(section)

                            if section.games.isEmpty {
                                noGamesTodayView
                            } else {
                                LazyVGrid(columns: leagueGridColumns, alignment: .leading, spacing: 12) {
                                    ForEach(section.games) { game in
                                        VStack(spacing: 8) {
                                            Button {
                                                selectedGame = game
                                            } label: {
                                                TodayGameCardView(
                                                    game: game,
                                                    favoriteTeamID: viewModel.selectedTeamID
                                                )
                                            }
                                            .buttonStyle(.plain)

                                            liveActivityButton(for: game)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .top)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(width: sectionWidth, alignment: .leading)
    }

    @ViewBuilder
    private var gamesFailureBanner: some View {
        if case let .failed(message) = viewModel.state, viewModel.games.isEmpty == false {
            KboEmptyStateView(
                title: "점수 갱신이 늦어지고 있습니다.",
                message: staleGamesMessage(fallback: message),
                systemImage: "wifi.exclamationmark",
                style: .card,
                actionTitle: "다시 시도",
                action: refresh
            )
            .frame(maxWidth: Layout.commandBarWidth, alignment: .leading)
        }
    }

    private func staleGamesMessage(fallback: String) -> String {
        guard let lastUpdatedAt = viewModel.lastUpdatedAt else { return fallback }
        return "\(KboDisplayDateFormatter.time(lastUpdatedAt))에 받은 내용입니다. 연결되면 자동으로 바뀝니다."
    }

    private func standingsSection(availableWidth: CGFloat) -> some View {
        let sectionWidth = min(Layout.standingsTableWidth, availableWidth)

        return VStack(alignment: .leading, spacing: 14) {
            sectionHeader(title: "팀 순위", subtitle: standingsSubtitle)

            switch viewModel.standingsState {
            case .idle where viewModel.standings.isEmpty,
                 .loading where viewModel.standings.isEmpty:
                standingsLoadingView
            case .failed(let message) where viewModel.standings.isEmpty:
                standingsFailureView(message: message)
            default:
                KboGlassPanel(style: .card) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        VStack(spacing: 0) {
                            TeamStandingHeaderRowView()

                            Divider()
                                .overlay(KboTheme.mutedBorder.opacity(0.75))

                            ForEach(Array(viewModel.standings.prefix(10).enumerated()), id: \.element.id) { index, standing in
                                TeamStandingRowView(
                                    standing: standing,
                                    isFavorite: standing.team.id == viewModel.selectedTeamID
                                )

                                if index < min(viewModel.standings.count, 10) - 1 {
                                    Divider()
                                        .overlay(KboTheme.mutedBorder.opacity(0.6))
                                }
                            }
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 12)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                }
                .frame(width: sectionWidth, alignment: .leading)
            }
        }
        .frame(width: sectionWidth, alignment: .leading)
    }

    @ViewBuilder
    private func liveActivityButton(for game: Game) -> some View {
        if let liveActivityState,
           let onToggleLiveActivity,
           liveActivityState(game) != .unavailable {
            let state = liveActivityState(game)

            KboPrimaryActionButton(
                title: state == .stop ? "Live Activity 종료" : "Live Activity 시작",
                systemImage: state == .stop ? "stop.circle" : "bolt.badge.clock",
                tint: state == .stop ? KboSemanticColorToken.warning : KboSemanticColorToken.statusLive
            ) {
                onToggleLiveActivity(game)
            }
        }
    }

    private var commandBarSubtitle: String {
        Self.commandBarSubtitle(
            activeDateString: viewModel.activeDateString,
            lastUpdatedAt: viewModel.lastUpdatedAt
        )
    }

    static func commandBarSubtitle(activeDateString: String, lastUpdatedAt: Date?) -> String {
        let dateText = KboDisplayDateFormatter.fullDate(activeDateString)

        guard let lastUpdatedAt else {
            return dateText
        }

        return "\(dateText) · \(KboDisplayDateFormatter.time(lastUpdatedAt)) 갱신"
    }

    private var standingsSubtitle: String {
        guard let season = viewModel.standingsSeason else {
            return "공식 KBO 시즌 순위와 최근 흐름입니다."
        }

        return "\(season) 시즌 공식 KBO 순위와 최근 흐름입니다."
    }

    private func contentWidth(for containerWidth: CGFloat) -> CGFloat {
        max(0, containerWidth - Layout.contentHorizontalPadding * 2)
    }

    private func sectionWidth(for availableWidth: CGFloat) -> CGFloat {
        min(Layout.leagueSectionWidth, availableWidth)
    }

    private func standingsBlockWidth(for availableWidth: CGFloat) -> CGFloat {
        min(Layout.commandBarWidth, availableWidth)
    }

    private func commandIcon(systemImage: String, title: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(KboTypographyToken.system(size: 14, weight: .bold, scaledBy: fontScale))

            Text(title)
                .font(KboTypographyToken.caption(scaledBy: fontScale))
        }
        .foregroundStyle(KboTheme.primaryText)
        .frame(width: 58, height: 48)
        .background(KboSurfaceToken.glassControl)
        .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.medium, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KboRadiusToken.medium, style: .continuous)
                .stroke(KboSurfaceToken.glassBorder.opacity(0.72), lineWidth: 1)
        }
    }

    private func sectionHeader(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(KboTypographyToken.headline(scaledBy: fontScale))
                .foregroundStyle(KboTheme.primaryText)

            Text(subtitle)
                .font(KboTypographyToken.footnote(scaledBy: fontScale))
                .foregroundStyle(KboTheme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var favoriteSectionHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 12) {
                Text("오늘의 초점")
                    .font(KboTypographyToken.headline(scaledBy: fontScale))
                    .foregroundStyle(KboTheme.primaryText)

                if let selectedTeam = viewModel.selectedTeam {
                    TeamBadgeView(
                        shortName: selectedTeam.name,
                        fullName: selectedTeam.id,
                        accentColor: TeamColorResolver.color(forTeamID: selectedTeam.id),
                        emphasis: .highlighted,
                        fixedWidth: 128,
                        logoSize: 22,
                        nameWidth: 54
                    )
                }

                Spacer(minLength: 0)
            }

            Text(favoriteSectionSubtitle)
                .font(KboTypographyToken.footnote(scaledBy: fontScale))
                .foregroundStyle(KboTheme.secondaryText)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var favoriteSectionSubtitle: String {
        if viewModel.selectedTeam == nil {
            return "응원팀을 고르면 오늘 화면과 메뉴바에서 먼저 보여줍니다."
        }

        if viewModel.favoriteGame == nil {
            return "응원팀 현황"
        }

        return "응원팀 현황 · 대표 경기"
    }

    private var filterPicker: some View {
        Picker("필터", selection: Binding(
            get: { viewModel.filter },
            set: { viewModel.setFilter($0) }
        )) {
            Text("전체").tag(GameListFilter.all)
            Text("진행 중").tag(GameListFilter.live)
            Text("예정").tag(GameListFilter.scheduled)
            Text("종료").tag(GameListFilter.final)
        }
        .pickerStyle(.segmented)
    }

    private var leagueGridColumns: [GridItem] {
        [
            GridItem(
                .adaptive(minimum: Layout.leagueCardMinimumWidth, maximum: 248),
                spacing: Layout.leagueGridSpacing,
                alignment: .top
            )
        ]
    }

    private var groupedLeagueGames: [GameDateSection] {
        if viewModel.games.isEmpty {
            return [
                GameDateSection(
                    date: viewModel.activeDateString,
                    games: []
                )
            ]
        }

        var grouped = Dictionary(grouping: viewModel.leagueGames, by: \.date)
        if viewModel.filter == .all, viewModel.todaysGames.isEmpty {
            grouped[viewModel.activeDateString] = []
        }

        let liveDates = Set(viewModel.leagueGames.filter { $0.status == .live }.map(\.date))
        return Self.orderedLeagueDates(
            Array(grouped.keys),
            liveDates: liveDates,
            activeDate: viewModel.activeDateString
        ).map { date in
            GameDateSection(
                date: date,
                games: TodayGames(date: date, games: grouped[date] ?? []).orderedGames(
                    filter: .all,
                    preferredTeamID: viewModel.selectedTeamID
                )
            )
        }
    }

    /// The backend sends the whole month: live dates and today first, then upcoming days, then past days from the latest.
    nonisolated static func orderedLeagueDates(_ dates: [String], liveDates: Set<String>, activeDate: String) -> [String] {
        let current = dates.filter { liveDates.contains($0) || $0 == activeDate }.sorted()
        let others = dates.filter { current.contains($0) == false }
        let upcoming = others.filter { $0 > activeDate }.sorted()
        let past = others.filter { $0 < activeDate }.sorted(by: >)
        return current + upcoming + past
    }

    private func dateSectionHeader(_ section: GameDateSection) -> some View {
        HStack(spacing: 10) {
            Text(section.formattedDate)
                .font(KboTypographyToken.headline(scaledBy: fontScale))
                .foregroundStyle(KboTheme.primaryText)

            Text("\(section.games.count)경기")
                .font(KboTypographyToken.caption(scaledBy: fontScale))
                .foregroundStyle(KboTheme.secondaryText)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(KboTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var loadingView: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
                .tint(KboColorToken.statusScheduled)

            Text("오늘 경기 데이터를 불러오는 중입니다.")
                .font(KboTypographyToken.body(scaledBy: fontScale))
                .foregroundStyle(KboTheme.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }

    private func failureView(message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.exclamationmark")
                .font(KboTypographyToken.system(size: 34, weight: .semibold, scaledBy: fontScale))
                .foregroundStyle(KboColorToken.warning)

            Text(message)
                .font(KboTypographyToken.body(scaledBy: fontScale))
                .foregroundStyle(KboTheme.primaryText)
                .multilineTextAlignment(.center)

            Button("다시 시도", action: refresh)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }

    @ViewBuilder
    private var emptyFavoriteView: some View {
        if viewModel.selectedTeam == nil {
            KboEmptyStateView(
                title: "응원팀을 선택해 주세요.",
                message: "응원팀을 고르면 오늘 화면과 메뉴바에서 먼저 보여줍니다.",
                systemImage: "person.crop.circle.badge.plus",
                style: .elevated,
                actionTitle: onSelectTeam == nil ? nil : "응원팀 선택",
                action: onSelectTeam
            )
        } else if viewModel.games.isEmpty {
            switch viewModel.state {
            case .failed:
                KboEmptyStateView(
                    title: "응원팀 경기를 확인하지 못했습니다.",
                    message: "연결되면 자동으로 표시합니다.",
                    systemImage: "wifi.exclamationmark",
                    style: .elevated
                )
            case .idle, .loading:
                gamesLoadingView
            case .loaded:
                noGamesTodayView
            }
        } else if viewModel.todaysGames.isEmpty {
            noGamesTodayView
        } else {
            KboEmptyStateView(
                title: "오늘은 응원팀 경기가 없습니다.",
                message: "리그 전체 경기 목록으로 이어서 확인하세요.",
                systemImage: "calendar.badge.clock",
                style: .elevated
            )
        }
    }

    private var emptyView: some View {
        KboEmptyStateView(
            title: "표시할 경기가 없습니다.",
            message: "선택한 상태에 맞는 경기가 아직 없거나 필터를 바꿔야 합니다.",
            systemImage: "line.3.horizontal.decrease.circle",
            style: .card
        )
    }

    private var noGamesTodayView: some View {
        KboEmptyStateView(
            title: NoGamesCopy.title(isOffSeason: viewModel.isOffSeason),
            message: NoGamesCopy.message(isOffSeason: viewModel.isOffSeason),
            systemImage: "calendar",
            style: .card
        )
    }

    private var gamesLoadingView: some View {
        inlineLoadingView("오늘 경기를 불러오는 중입니다.")
    }

    private var standingsLoadingView: some View {
        inlineLoadingView("팀 순위를 불러오는 중입니다.")
    }

    private func inlineLoadingView(_ text: String) -> some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
                .tint(KboColorToken.statusScheduled)

            Text(text)
                .font(KboTypographyToken.footnote(scaledBy: fontScale))
                .foregroundStyle(KboTheme.secondaryText)
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .padding(.horizontal, 16)
        .background(KboTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.large, style: .continuous))
    }

    private func standingsFailureView(message: String) -> some View {
        KboEmptyStateView(
            title: "팀 순위를 불러오지 못했습니다.",
            message: message,
            systemImage: "list.number",
            style: .card
        )
    }

    private func gamesFailureView(message: String) -> some View {
        KboEmptyStateView(
            title: "경기 데이터를 불러오지 못했습니다.",
            message: message,
            systemImage: "wifi.exclamationmark",
            style: .card,
            actionTitle: "다시 시도",
            action: refresh
        )
    }

    private var backgroundView: some View {
        LinearGradient(
            colors: [
                KboColorToken.appBackgroundTop,
                KboColorToken.appBackgroundPrimary,
                KboColorToken.appBackgroundSecondary
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

private struct GameDateSection: Identifiable {
    let date: String
    let games: [Game]

    var id: String { date }

    var formattedDate: String {
        KboDisplayDateFormatter.fullDate(date)
    }
}

/// Wording for a day without games, shared by the main window and the menu bar popover.
public enum NoGamesCopy {
    public static func title(isOffSeason: Bool) -> String {
        isOffSeason ? "지금은 비시즌입니다." : "오늘은 경기가 없습니다."
    }

    public static func message(isOffSeason: Bool) -> String {
        isOffSeason
            ? "새 시즌 경기가 열리면 여기에 표시합니다."
            : "경기 편성이 바뀌면 여기에 표시합니다."
    }
}

enum KboDisplayDateFormatter {
    /// 24-hour Korean time, independent of the Mac's region and time zone.
    static func time(_ date: Date) -> String {
        timeFormatter.string(from: date)
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    static func fullDate(_ value: String) -> String {
        guard let date = inputFormatter.date(from: value) else {
            return value
        }

        return outputFormatter.string(from: date)
    }

    private static let inputFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "yyyyMMdd"
        return formatter
    }()

    private static let outputFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "yyyy.MM.dd (E)"
        return formatter
    }()
}

private struct MyTeamSummaryCardView: View {
    let team: KboTeamOption
    let record: TeamRecordSummary?
    let game: Game?
    @Environment(\.kboFontScale) private var fontScale

    var body: some View {
        KboGlassPanel(style: .elevated) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("응원팀 현황")
                        .font(KboTypographyToken.caption(scaledBy: fontScale))
                        .foregroundStyle(KboTheme.secondaryText)

                    HStack(spacing: 8) {
                        TeamLogoTokenView(teamID: team.id, fallbackName: team.name)
                            .frame(width: 28, height: 28)

                        Text(team.koreanFullName)
                            .font(KboTypographyToken.headline(scaledBy: fontScale))
                            .foregroundStyle(KboTheme.primaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }

                Divider()
                    .overlay(accentColor.opacity(0.42))
                    .overlay(KboColorToken.teamBorderLift)

                KboMetricRow(metrics, layout: .vertical)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(14)
            .background(
                LinearGradient(
                    colors: [
                        accentColor.opacity(0.16),
                        accentColor.opacity(0.04)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
    }

    private var accentColor: Color {
        TeamColorResolver.color(forTeamID: team.id)
    }

    private var rankText: String {
        record?.rank.map { "\($0)위" } ?? "-"
    }

    private var recordText: String {
        guard let record else { return "정보 준비 중" }
        return "\(record.wins)승 \(record.losses)패 \(record.draws)무"
    }

    private var metrics: [KboMetricValue] {
        var values = [
            KboMetricValue(title: "순위", value: rankText),
            KboMetricValue(title: "시즌", value: recordText)
        ]

        if let streak = record?.streak, streak.isEmpty == false {
            values.append(KboMetricValue(title: "흐름", value: streak, tint: streakTint(for: streak)))
        }

        return values
    }

    private func streakTint(for streak: String) -> Color? {
        StreakTintResolver.tint(for: streak)
    }
}

private enum StreakTintResolver {
    static func tint(for streak: String?) -> Color? {
        guard let streak, streak.isEmpty == false else {
            return nil
        }

        if streak.contains("승") {
            return KboSemanticColorToken.accentRed
        }

        if streak.contains("패") {
            return KboSemanticColorToken.statusScheduled
        }

        return nil
    }
}

private struct TeamStandingHeaderRowView: View {
    var body: some View {
        TeamStandingTableRowLayout(
            rank: "순위",
            teamID: nil,
            team: "팀",
            wins: "승",
            draws: "무",
            losses: "패",
            winRate: "승률",
            gamesBack: "승차",
            recentTen: "최근 10경기",
            streak: "최근 흐름",
            rankColor: KboTheme.secondaryText,
            teamColor: KboTheme.secondaryText,
            valueColor: KboTheme.secondaryText,
            streakColor: KboTheme.secondaryText,
            isHeader: true
        )
    }
}

private struct TeamStandingRowView: View {
    let standing: TeamStanding
    let isFavorite: Bool

    var body: some View {
        TeamStandingTableRowLayout(
            rank: rankText,
            teamID: standing.team.id,
            team: standing.team.name,
            wins: "\(standing.wins)",
            draws: "\(standing.draws)",
            losses: "\(standing.losses)",
            winRate: valueText(standing.winRate),
            gamesBack: valueText(standing.gamesBack),
            recentTen: valueText(standing.recentTen),
            streak: streakText(standing.streak),
            rankColor: KboTheme.primaryText,
            teamColor: KboTheme.primaryText,
            valueColor: KboTheme.primaryText,
            streakColor: streakTint ?? KboTheme.primaryText,
            isHeader: false
        )
        // The neutral layer keeps the row visible for dark team colors in dark mode.
        .background(isFavorite ? accentColor.opacity(0.12) : Color.clear)
        .background(isFavorite ? KboTheme.primaryText.opacity(0.07) : Color.clear)
    }

    private var accentColor: Color {
        TeamColorResolver.color(forTeamID: standing.team.id)
    }

    private var rankText: String {
        standing.rank.map { "\($0)" } ?? "-"
    }

    private var streakTint: Color? {
        StreakTintResolver.tint(for: standing.streak)
    }

    private func valueText(_ value: String?) -> String {
        guard let value, value.isEmpty == false else {
            return "-"
        }

        return value
    }

    private func streakText(_ value: String?) -> String {
        let text = valueText(value)
        guard text.hasSuffix("승") || text.hasSuffix("패") else {
            return text
        }

        let suffix = text.hasSuffix("승") ? "승" : "패"
        let countText = text.dropLast()
        guard Int(countText) != nil else {
            return text
        }

        return "\(countText)연\(suffix)"
    }
}

private struct TeamStandingTableRowLayout: View {
    let rank: String
    let teamID: String?
    let team: String
    let wins: String
    let draws: String
    let losses: String
    let winRate: String
    let gamesBack: String
    let recentTen: String
    let streak: String
    let rankColor: Color
    let teamColor: Color
    let valueColor: Color
    let streakColor: Color
    let isHeader: Bool
    @Environment(\.kboFontScale) private var fontScale

    var body: some View {
        HStack(spacing: 12) {
            cell(rank, width: 34, alignment: .center, color: rankColor)

            TeamStandingLogoCellView(
                teamID: teamID,
                accentColor: teamColor,
                isHeader: isHeader
            )

            cell(team, width: 112, alignment: .leading, color: teamColor)

            valueCell(wins, width: 44)
            valueCell(draws, width: 44)
            valueCell(losses, width: 44)
            valueCell(winRate, width: 66)
            valueCell(gamesBack, width: 60)
            cell(recentTen, width: 112, alignment: .center, color: isHeader ? KboTheme.secondaryText : valueColor)
            cell(streak, width: 112, alignment: .center, color: streakColor)
        }
        .padding(.vertical, isHeader ? 9 : 10)
    }

    private func valueCell(_ text: String, width: CGFloat) -> some View {
        cell(text, width: width, alignment: .trailing, color: isHeader ? KboTheme.secondaryText : valueColor)
    }

    private func cell(_ text: String, width: CGFloat, alignment: Alignment, color: Color) -> some View {
        Text(text)
            .font(tableFont)
            .foregroundStyle(color)
            .lineLimit(1)
            .frame(width: width, alignment: alignment)
            .monospacedDigit()
    }

    private var tableFont: Font {
        KboTypographyToken.system(size: 12, weight: .semibold, scaledBy: fontScale)
    }
}

private struct TeamStandingLogoCellView: View {
    let teamID: String?
    let accentColor: Color
    let isHeader: Bool
    @Environment(\.kboFontScale) private var fontScale

    var body: some View {
        Group {
            if isHeader {
                Color.clear
            } else {
                TeamLogoTokenView(teamID: teamID, fallbackName: "")
            }
        }
        .frame(width: 26, height: 26)
    }
}

enum ProbablePitcherChipFormatter {
    static func warningText(for status: StarterStatus) -> String? {
        switch status {
        case .missing:
            return "확인 필요"
        case .ready, .notDue:
            return nil
        }
    }

    static func displayText(for pitcher: ProbablePitcher) -> String? {
        guard let name = trimmed(pitcher.name) else {
            return nil
        }

        guard let record = pitcher.record else {
            return name
        }

        var parts: [String] = []

        switch (record.wins, record.losses) {
        case let (.some(wins), .some(losses)):
            parts.append("\(wins)승 \(losses)패")
        case let (.some(wins), .none):
            parts.append("\(wins)승")
        case let (.none, .some(losses)):
            parts.append("\(losses)패")
        default:
            break
        }

        if let era = record.era {
            parts.append("ERA \(format(era))")
        }

        if let whip = record.whip {
            parts.append("WHIP \(format(whip))")
        }

        guard parts.isEmpty == false else {
            return name
        }

        return "\(name) · \(parts.joined(separator: " · "))"
    }

    private static func trimmed(_ value: String?) -> String? {
        guard let value else {
            return nil
        }

        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func format(_ value: Double) -> String {
        String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}

private struct FeaturedGameCardView: View {
    let game: Game
    let favoriteTeamID: String?
    @Environment(\.kboFontScale) private var fontScale

    private enum Layout {
        static let badgeWidth: CGFloat = 124
        static let nameWidth: CGFloat = 54
        static let scoreWidth: CGFloat = 64
        static let logoSize: CGFloat = 24
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            featuredHeader

            HStack(alignment: .top, spacing: 12) {
                featuredTeamRow(
                    team: game.awayTeam,
                    score: game.score.away,
                    isFavorite: game.awayTeam.id == favoriteTeamID,
                    showsScore: game.showsScore,
                    playerRole: playerRole(for: game.awayTeam)
                )

                Spacer(minLength: 16)

                centerGameState

                Spacer(minLength: 16)

                featuredTeamRow(
                    team: game.homeTeam,
                    score: game.score.home,
                    isFavorite: game.homeTeam.id == favoriteTeamID,
                    showsScore: game.showsScore,
                    playerRole: playerRole(for: game.homeTeam)
                )
            }

            gameMetaRow

            stateContextStrip

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background {
            KboColorToken.featuredGameBase
            cardGradient
            TeamMatchupGradient.readabilityScrim
        }
        .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.large, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KboRadiusToken.large, style: .continuous)
                .stroke(KboSurfaceToken.cardBorder, lineWidth: 1)
        }
    }

    private var featuredHeader: some View {
        HStack(alignment: .center, spacing: 9) {
            LiveBadgeView(text: statusPillText, style: badgeStyle)

            Text(gameDateTimeText)
                .font(KboTypographyToken.caption(scaledBy: fontScale))
                .foregroundStyle(cardSecondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .layoutPriority(1)

            Spacer(minLength: 8)

            Text("대표 경기")
                .font(KboTypographyToken.caption(scaledBy: fontScale))
                .foregroundStyle(featuredHighlightColor)
                .lineLimit(1)

            Image(systemName: "chevron.right")
                .font(KboTypographyToken.caption(scaledBy: fontScale))
                .foregroundStyle(cardSecondaryText)
        }
    }

    private var gameDateTimeText: String {
        let date = GameDateSection(date: game.date, games: []).formattedDate
        let time = game.startTime.map(KboDisplayDateFormatter.time) ?? "시간 미정"
        return "\(date) · \(time)"
    }

    private var cardGradient: LinearGradient {
        TeamMatchupGradient.background(
            awayTeamID: game.awayTeam.id,
            homeTeamID: game.homeTeam.id
        )
    }

    private var cardAccent: Color {
        switch game.status {
        case .live:
            return KboColorToken.statusLive
        case .scheduled:
            return KboColorToken.statusScheduled
        case .final:
            return KboColorToken.statusFinal
        case .delayed:
            return KboColorToken.statusDelayed
        case .cancelled, .unknown:
            return KboTheme.secondaryText
        }
    }

    private var featuredHighlightColor: Color {
        Color.white.opacity(0.92)
    }

    private var cardPrimaryText: Color {
        Color.white.opacity(0.95)
    }

    private var cardSecondaryText: Color {
        Color.white.opacity(0.68)
    }

    private var statusPillText: String {
        switch game.status {
        case .scheduled:
            return "예정"
        case .live:
            return "LIVE"
        case .final:
            return "FINAL"
        case .delayed:
            return "지연"
        case .cancelled:
            return "취소"
        case .unknown:
            return "확인 중"
        }
    }

    private var badgeStyle: LiveBadgeView.Style {
        switch game.status {
        case .live:
            return .live
        case .scheduled:
            return .scheduled
        case .final:
            return .final
        case .delayed, .cancelled, .unknown:
            return .delayed
        }
    }

    private func featuredTeamRow(team: Team, score: Int, isFavorite: Bool, showsScore: Bool, playerRole: FeaturedCurrentPlayerRole?) -> some View {
        VStack(spacing: 8) {
            TeamBadgeView(
                shortName: team.name,
                fullName: team.id,
                accentColor: TeamColorResolver.color(forTeamID: team.id),
                emphasis: isFavorite ? .highlighted : .normal,
                fixedWidth: Layout.badgeWidth,
                logoSize: Layout.logoSize,
                nameWidth: Layout.nameWidth,
                foregroundColor: cardPrimaryText
            )

            if showsScore {
                Text("\(score)")
                    .font(KboTypographyToken.system(size: 34, weight: .black, scaledBy: fontScale))
                    .monospacedDigit()
                    .foregroundStyle(cardPrimaryText)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: Layout.scoreWidth, alignment: .center)
            }

            if let playerRole {
                currentPlayerView(playerRole)
            }
        }
        .frame(width: Layout.badgeWidth, alignment: .center)
    }

    private var centerGameState: some View {
        VStack(spacing: 8) {
            Text(centerLabel)
                .font(KboTypographyToken.system(size: game.status == .live ? 14 : 13, weight: .black, scaledBy: fontScale))
                .foregroundStyle(game.status == .live ? cardSecondaryText : featuredHighlightColor)
                .lineLimit(1)

            if game.status == .live, game.count != nil || game.bases != nil || game.inning != nil {
                FeaturedGameStateBlockView(
                    inning: game.inning,
                    count: game.count,
                    bases: game.bases
                )
            }
        }
        .frame(width: 104, alignment: .center)
    }

    private var centerLabel: String {
        switch game.status {
        case .scheduled:
            return "VS"
        case .live:
            return "LIVE"
        case .final:
            return "FINAL"
        case .delayed:
            return "지연"
        case .cancelled:
            return "취소"
        case .unknown:
            return "확인 중"
        }
    }

    @ViewBuilder
    private var gameMetaRow: some View {
        HStack(spacing: 12) {
            if let venue = game.venue {
                Label(venue, systemImage: "mappin.and.ellipse")
            }

            if game.status == .live || game.status == .final, let inningText = GameProjectionFormatter.inningText(for: game) {
                Label(inningText, systemImage: game.status == .live ? "baseball.diamond.bases" : "checkmark.seal")
            }

            if game.broadcastChannels.isEmpty == false {
                Label(game.broadcastChannels.joined(separator: ", "), systemImage: "tv")
            }
        }
        .font(KboTypographyToken.caption(scaledBy: fontScale))
        .foregroundStyle(cardSecondaryText)
        .lineLimit(1)
    }

    @ViewBuilder
    private var stateContextStrip: some View {
        switch game.status {
        case .scheduled:
            scheduledContextStrip
        case .live:
            liveContextStrip
        case .final:
            finalContextStrip
        case .delayed, .cancelled, .unknown:
            statusContextStrip
        }
    }

    private var scheduledContextStrip: some View {
        Group {
            if hasProbablePitcherRecord {
                VStack(alignment: .leading, spacing: 8) {
                    scheduledContextChips
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                contextChipRow {
                    scheduledContextChips
                }
            }
        }
    }

    @ViewBuilder
    private var scheduledContextChips: some View {
        situationChip(title: "예정", value: startTimeText, systemImage: "clock.fill")

        if let starterWarning = ProbablePitcherChipFormatter.warningText(for: game.starterStatus) {
            situationChip(title: "선발", value: starterWarning, systemImage: "exclamationmark.triangle.fill")
        }

        if let awayPitcher = ProbablePitcherChipFormatter.displayText(for: game.probablePitchers.away) {
            situationChip(title: "원정 선발", value: awayPitcher, systemImage: "baseball.fill", allowMultilineValue: true)
        }

        if let homePitcher = ProbablePitcherChipFormatter.displayText(for: game.probablePitchers.home) {
            situationChip(title: "홈 선발", value: homePitcher, systemImage: "baseball.fill", allowMultilineValue: true)
        }
    }

    private var hasProbablePitcherRecord: Bool {
        game.probablePitchers.away.record != nil || game.probablePitchers.home.record != nil
    }

    private var liveContextStrip: some View {
        contextChipRow {
            if let recentPlay = GameProjectionFormatter.shortRecentPlay(game.recentPlay, limit: 42) {
                situationChip(title: "최근", value: recentPlay, systemImage: "quote.bubble.fill")
            }

            // With an inning, both players are already listed under the scores.
            if game.inning == nil, let batter = game.current?.batter?.trimmingCharacters(in: .whitespacesAndNewlines), batter.isEmpty == false {
                situationChip(title: "타자", value: batter, systemImage: "figure.baseball")
            }

            if game.inning == nil, let pitcher = game.current?.pitcher?.trimmingCharacters(in: .whitespacesAndNewlines), pitcher.isEmpty == false {
                situationChip(title: "투수", value: pitcher, systemImage: "baseball.fill")
            }
        }
    }

    private var finalContextStrip: some View {
        contextChipRow {
            if let boxScore = game.boxScore {
                situationChip(title: "안타", value: "\(boxScore.away.hits ?? 0):\(boxScore.home.hits ?? 0)", systemImage: "baseball")
                situationChip(title: "실책", value: "\(boxScore.away.errors ?? 0):\(boxScore.home.errors ?? 0)", systemImage: "exclamationmark.triangle.fill")
            }

            if let win = game.pitcherDecisions?.win?.trimmingCharacters(in: .whitespacesAndNewlines), win.isEmpty == false {
                situationChip(title: "승", value: win, systemImage: "checkmark.seal.fill")
            }

            if let loss = game.pitcherDecisions?.loss?.trimmingCharacters(in: .whitespacesAndNewlines), loss.isEmpty == false {
                situationChip(title: "패", value: loss, systemImage: "xmark.seal.fill")
            }

            if game.boxScore == nil && game.pitcherDecisions == nil {
                situationChip(title: "종료", value: GameProjectionFormatter.scoreLine(for: game), systemImage: "checkmark.seal")
            }
        }
    }

    private var statusContextStrip: some View {
        contextChipRow {
            situationChip(title: "상태", value: statusPillText, systemImage: "exclamationmark.circle.fill")
            situationChip(title: "예정", value: startTimeText, systemImage: "clock.fill")
        }
    }

    private func contextChipRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 10) {
                content()
            }

            VStack(alignment: .leading, spacing: 8) {
                content()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var startTimeText: String {
        game.startTime.map(KboDisplayDateFormatter.time) ?? "시간 미정"
    }

    private func situationChip(title: String, value: String, systemImage: String, allowMultilineValue: Bool = false) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(KboTypographyToken.system(size: 9, weight: .bold, scaledBy: fontScale))
                .foregroundStyle(featuredHighlightColor)

            Text(title)
                .font(KboTypographyToken.system(size: 9, weight: .black, scaledBy: fontScale))
                .foregroundStyle(cardSecondaryText)

            Text(value)
                .font(KboTypographyToken.system(size: 11, weight: .semibold, scaledBy: fontScale))
                .foregroundStyle(cardPrimaryText)
                .lineLimit(allowMultilineValue ? 2 : 1)
                .fixedSize(horizontal: false, vertical: allowMultilineValue)
                .minimumScaleFactor(allowMultilineValue ? 1.0 : 0.72)
        }
        .frame(maxWidth: allowMultilineValue ? .infinity : nil, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.14))
        .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        }
    }

    private func playerRole(for team: Team) -> FeaturedCurrentPlayerRole? {
        guard game.status == .live else { return nil }
        let batter = game.current?.batter?.trimmingCharacters(in: .whitespacesAndNewlines)
        let pitcher = game.current?.pitcher?.trimmingCharacters(in: .whitespacesAndNewlines)
        let activeBatter = batter?.isEmpty == false ? batter : nil
        let activePitcher = pitcher?.isEmpty == false ? pitcher : nil

        guard let half = game.inning?.half else {
            return nil
        }

        if team.id == battingTeamID(for: half), let activeBatter {
            return FeaturedCurrentPlayerRole(kind: .batter, name: activeBatter)
        }

        if team.id == pitchingTeamID(for: half), let activePitcher {
            return FeaturedCurrentPlayerRole(kind: .pitcher, name: activePitcher)
        }

        return nil
    }

    private func battingTeamID(for half: InningHalf) -> String {
        half == .top ? game.awayTeam.id : game.homeTeam.id
    }

    private func pitchingTeamID(for half: InningHalf) -> String {
        half == .top ? game.homeTeam.id : game.awayTeam.id
    }

    private func currentPlayerView(_ playerRole: FeaturedCurrentPlayerRole) -> some View {
        HStack(spacing: 6) {
            if let battingOrder = playerRole.battingOrder {
                Text(String(battingOrder))
                    .font(KboTypographyToken.system(size: 11, weight: .black, scaledBy: fontScale))
                    .foregroundStyle(.white)
                    .frame(width: 19, height: 19)
                    .background(KboColorToken.statusScheduled.opacity(0.9))
                    .clipShape(Circle())
            }

            if let positionText = playerRole.positionText {
                Text(positionText)
                    .font(KboTypographyToken.system(size: 12, weight: .bold, scaledBy: fontScale))
                    .foregroundStyle(cardSecondaryText)
                    .lineLimit(1)
            }

            Text(playerRole.name)
                .font(KboTypographyToken.system(size: 13, weight: .semibold, scaledBy: fontScale))
                .foregroundStyle(cardPrimaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .frame(maxWidth: Layout.badgeWidth, minHeight: 32)
        .background(Color.white.opacity(0.14))
        .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.medium, style: .continuous))
    }
}

private struct FeaturedCurrentPlayerRole {
    enum Kind {
        case batter
        case pitcher
    }

    let kind: Kind
    let name: String
    let battingOrder: Int? = nil
    let position: String? = nil

    var positionText: String? {
        switch kind {
        case .batter:
            return position
        case .pitcher:
            return "P"
        }
    }
}

private struct FeaturedGameStateBlockView: View {
    let inning: InningState?
    let count: CountState?
    let bases: BasesState?

    var body: some View {
        VStack(spacing: 8) {
            if let inning {
                inningIndicator(inning)
            }

            if let count {
                CountLampsView(count: count)
            }

            if let bases {
                BaseDiamondView(
                    firstOccupied: bases.first,
                    secondOccupied: bases.second,
                    thirdOccupied: bases.third
                )
                .frame(width: 42, height: 32)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .frame(width: 104)
        .background(Color.white.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KboRadiusToken.small, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        }
        .fixedSize(horizontal: true, vertical: true)
        // The featured card is dark in both appearances, so the lamps and bases use their dark colors.
        .environment(\.colorScheme, .dark)
    }

    private func inningIndicator(_ inning: InningState) -> some View {
        HStack(spacing: 4) {
            Text(String(inning.number))
                .monospacedDigit()

            Text(inning.half == .top ? "▲" : "▼")
                .font(.system(size: 8, weight: .black))
                .baselineOffset(0.5)
        }
        .font(.system(size: 12, weight: .black))
        .foregroundStyle(KboColorToken.statusScheduled)
        .lineLimit(1)
    }
}

private struct CountLampsView: View {
    let count: CountState

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            countRow(label: "B", value: count.balls, total: 3, color: KboColorToken.success)
            countRow(label: "S", value: count.strikes, total: 2, color: KboColorToken.warning)
            countRow(label: "O", value: count.outs, total: 2, color: KboColorToken.danger)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("볼 \(count.balls), 스트라이크 \(count.strikes), 아웃 \(count.outs)")
    }

    private func countRow(label: String, value: Int, total: Int, color: Color) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .black))
                .foregroundStyle(KboTheme.secondaryText)
                .frame(width: 8, alignment: .leading)

            ForEach(0..<total, id: \.self) { index in
                Circle()
                    .fill(index < clamped(value, total: total) ? color : color.opacity(0.18))
                    .frame(width: 7, height: 7)
                    .overlay {
                        Circle()
                            .stroke(color.opacity(0.45), lineWidth: 0.8)
                    }
            }
        }
    }

    private func clamped(_ value: Int, total: Int) -> Int {
        min(max(value, 0), total)
    }
}

private struct TodayGameCardView: View {
    let game: Game
    let favoriteTeamID: String?
    @Environment(\.kboFontScale) private var fontScale

    private enum Layout {
        static let badgeWidth: CGFloat = 100
        static let nameWidth: CGFloat = 44
        static let scoreWidth: CGFloat = 46
        static let logoSize: CGFloat = 20
        static let metaIconWidth: CGFloat = 18
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                statusRow

                if let inningText = rightStatusText {
                    InningStateView(text: inningText)
                }

                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 10) {
                teamRow(team: game.awayTeam, score: game.score.away)
                teamRow(team: game.homeTeam, score: game.score.home)
            }

            metaRow

            if game.status == .live {
                liveContext
            }

            if let recentPlay = game.recentPlay, recentPlay.isEmpty == false {
                Text(recentPlay)
                    .font(KboTypographyToken.footnote(scaledBy: fontScale))
                    .foregroundStyle(KboTheme.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(KboTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.large, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KboRadiusToken.large, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
            if game.involves(teamID: favoriteTeamID ?? "") {
                RoundedRectangle(cornerRadius: KboRadiusToken.large, style: .continuous)
                    .stroke(KboColorToken.teamBorderLift, lineWidth: 1)
            }
        }
        .shadow(color: KboColorToken.shadow.opacity(0.06), radius: 3, x: 0, y: 1)
    }

    private var borderColor: Color {
        if game.involves(teamID: favoriteTeamID ?? "") {
            return TeamColorResolver.color(forTeamID: favoriteTeamID ?? "").opacity(0.6)
        }

        return KboTheme.mutedBorder
    }

    private var statusRow: some View {
        LiveBadgeView(text: statusBadgeText, style: badgeStyle)
    }

    @ViewBuilder
    private var metaRow: some View {
        if metaItems.isEmpty == false {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(metaItems.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .center, spacing: 8) {
                        Image(systemName: item.systemImage)
                            .frame(width: Layout.metaIconWidth, alignment: .center)

                        Text(item.text)
                            .lineLimit(1)

                        Spacer(minLength: 0)
                    }
                }
            }
            .font(KboTypographyToken.caption(scaledBy: fontScale))
            .foregroundStyle(KboTheme.secondaryText.opacity(0.86))
            .padding(.top, 2)
        }
    }

    private var metaItems: [(systemImage: String, text: String)] {
        var items: [(systemImage: String, text: String)] = []

        if game.status != .scheduled, let startTime = game.startTime {
            items.append(("clock", KboDisplayDateFormatter.time(startTime)))
        }

        if let venue = game.venue, venue.isEmpty == false {
            items.append(("mappin.and.ellipse", venue))
        }

        if game.broadcastChannels.isEmpty == false {
            items.append(("tv", game.broadcastChannels.joined(separator: ", ")))
        }

        return items
    }

    private func teamRow(team: Team, score: Int) -> some View {
        HStack(spacing: 8) {
            TeamBadgeView(
                shortName: team.name,
                fullName: team.id,
                accentColor: TeamColorResolver.color(forTeamID: team.id),
                emphasis: team.id == favoriteTeamID ? .highlighted : .normal,
                fixedWidth: Layout.badgeWidth,
                logoSize: Layout.logoSize,
                nameWidth: Layout.nameWidth
            )

            if game.showsScore {
                ScoreDigitsView(score: score, mode: .scoreboardCompact)
                    .frame(minWidth: Layout.scoreWidth, alignment: .trailing)
            } else {
                Text("–")
                    .font(KboTypographyToken.system(size: 24, weight: .bold, scaledBy: fontScale))
                    .foregroundStyle(KboTheme.secondaryText.opacity(0.42))
                    .frame(minWidth: Layout.scoreWidth, alignment: .trailing)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var liveContext: some View {
        HStack(alignment: .center, spacing: 8) {
            if let count = game.count {
                CountLampsView(count: count)
            }

            Spacer(minLength: 0)

            if let bases = game.bases {
                BaseDiamondView(
                    firstOccupied: bases.first,
                    secondOccupied: bases.second,
                    thirdOccupied: bases.third
                )
                .frame(width: 34, height: 34)
            }
        }
    }

    private var rightStatusText: String? {
        switch game.status {
        case .scheduled:
            return game.startTime.map(KboDisplayDateFormatter.time) ?? "시간 미정"
        case .live:
            return GameProjectionFormatter.inningText(for: game)
        case .final:
            let inningText = GameProjectionFormatter.inningText(for: game)
            return inningText == statusBadgeText ? nil : inningText
        case .delayed:
            return game.startTime.map(KboDisplayDateFormatter.time) ?? "시간 미정"
        case .cancelled, .unknown:
            return nil
        }
    }

    private var statusBadgeText: String {
        switch game.status {
        case .live:
            return "LIVE"
        case .scheduled:
            return "예정"
        case .final:
            return "종료"
        case .delayed:
            return "지연"
        case .cancelled:
            return "취소"
        case .unknown:
            return "확인 필요"
        }
    }

    private var badgeStyle: LiveBadgeView.Style {
        switch game.status {
        case .live:
            return .live
        case .scheduled:
            return .scheduled
        case .final:
            return .final
        case .delayed, .cancelled, .unknown:
            return .delayed
        }
    }

}
