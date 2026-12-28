import SwiftUI

/// Colors of a ballpark's scoreboard, picked by eye from photos of the real boards. LED boards look the
/// same day and night, so these stay fixed in both appearances.
public struct KboScoreboardPalette: Sendable, Equatable {
    public let board: Color
    /// Lineup and field columns on either side.
    public let column: Color
    /// Team name bar above a column.
    public let header: Color
    /// Set when the right-hand team's bar has its own color.
    public let trailingHeader: Color
    public let headerText: Color
    /// Row of the player at bat.
    public let batter: Color
    public let text: Color
    /// Small labels in the middle, and the side at bat.
    public let accent: Color
    public let number: Color
    /// Box behind the batting order, on boards that have one.
    public let numberBox: Color?
    public let position: Color
    /// Today's at-bats and hits.
    public let today: Color
    public let line: Color
    public let lineText: Color
    public let inning: Color
    public let runs: Color
    public let pitcherPanel: Color?
    public let batterPanel: Color?
    /// Solid strips at the two ends of the board.
    public let leadingEdge: Color?
    public let trailingEdge: Color?

    public var rule: Color { Color.white.opacity(0.14) }
    public var lineRule: Color { lineText.opacity(0.18) }

    init(
        board: Int, column: Int, header: Int, trailingHeader: Int? = nil, headerText: Int = 0xFFFFFF, batter: Int,
        text: Int = 0xFFFFFF, accent: Int, number: Int, numberBox: Int? = nil, position: Int, today: Int,
        line: Int, lineText: Int? = nil, inning: Int, runs: Int, pitcher: Int? = nil, batterPanel: Int? = nil,
        leading: Int? = nil, trailing: Int? = nil
    ) {
        self.board = Self.color(board)
        self.column = Self.color(column)
        self.header = Self.color(header)
        self.trailingHeader = Self.color(trailingHeader ?? header)
        self.headerText = Self.color(headerText)
        self.batter = Self.color(batter)
        self.text = Self.color(text)
        self.accent = Self.color(accent)
        self.number = Self.color(number)
        self.numberBox = numberBox.map(Self.color)
        self.position = Self.color(position)
        self.today = Self.color(today)
        self.line = Self.color(line)
        self.lineText = Self.color(lineText ?? text)
        self.inning = Self.color(inning)
        self.runs = Self.color(runs)
        self.pitcherPanel = pitcher.map(Self.color)
        self.batterPanel = batterPanel.map(Self.color)
        self.leadingEdge = leading.map(Self.color)
        self.trailingEdge = trailing.map(Self.color)
    }

    /// The made-up player drawn where a real board shows a photo.
    public static let playerJersey = color(0xF2F0EC)
    public static let playerSkin = color(0xC1967A)
    public static let playerShade = color(0x8F6B55)

    private static func color(_ value: Int) -> Color {
        Color(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

extension KboScoreboardPalette {
    /// Parks with no board of their own to follow.
    public static let neutral = KboScoreboardPalette(
        board: 0x0B0E13, column: 0x11151C, header: 0x1B212B, batter: 0x2A313D, accent: 0xFFC82E, number: 0x9AA3B0,
        position: 0x9AA3B0, today: 0xFFFFFF, line: 0x0B0E13, inning: 0x9AA3B0, runs: 0xFFFFFF
    )
    /// 잠실, LG home games: crimson over black.
    public static let jamsilLG = KboScoreboardPalette(
        board: 0x14090C, column: 0x1E0B10, header: 0x8E1230, batter: 0xA5163A, accent: 0xFFD24A, number: 0xF3B7C3,
        position: 0xE7A0AE, today: 0xFFE08A, line: 0x6E0E26, inning: 0xF3C9D1, runs: 0xFFE08A
    )
    /// 잠실, 두산 home games: navy with sky-blue labels.
    public static let jamsilOB = KboScoreboardPalette(
        board: 0x070C1C, column: 0x0C1530, header: 0x1B3A82, batter: 0x24509F, accent: 0x6FB2FF, number: 0x9CC4FF,
        position: 0x7FB0F0, today: 0xFFFFFF, line: 0x0A1230, inning: 0x8FB4E8, runs: 0xFFFFFF
    )
    /// 고척: black and burgundy with a pale lavender linescore strip.
    public static let gocheok = KboScoreboardPalette(
        board: 0x0D080B, column: 0x170C13, header: 0x7A1244, batter: 0x9A1A58, accent: 0xF05BA0, number: 0xF29CC5,
        position: 0xD9A3BD, today: 0xFFFFFF, line: 0xDDD6EA, lineText: 0x1D1626, inning: 0x5D4F75, runs: 0x9A1A58
    )
    /// 문학: a wide black board with red headers.
    public static let incheon = KboScoreboardPalette(
        board: 0x0A0A0C, column: 0x131316, header: 0xB3141F, batter: 0x7F1119, accent: 0xFF5A4F, number: 0xFFB4AE,
        position: 0xA9A9B0, today: 0xFFFFFF, line: 0x0A0A0C, inning: 0xA9A9B0, runs: 0xFF6A5F
    )
    /// 수원: black, with the batting order in red number boxes and the batter's row in green.
    public static let suwon = KboScoreboardPalette(
        board: 0x0B0B0B, column: 0x151515, header: 0x2A2A2A, batter: 0x1F7A2A, accent: 0xFF4A46, number: 0xFFFFFF,
        numberBox: 0xC8161D, position: 0xB5B5B5, today: 0xFFD75E, line: 0x101010, inning: 0xB5B5B5, runs: 0xFFFFFF
    )
    /// 대전: black, with the batter's row and the current inning in red and orange runs.
    public static let daejeon = KboScoreboardPalette(
        board: 0x0E0C0B, column: 0x181412, header: 0x3A2A1F, batter: 0xCF2E20, accent: 0xFF5A3C, number: 0xFFB37A,
        position: 0xB8A89C, today: 0xFFFFFF, line: 0x0E0C0B, inning: 0xB8A89C, runs: 0xFFA02E
    )
    /// 대구: blue panels, the batter's row in red, white digits, yellow runs.
    public static let daegu = KboScoreboardPalette(
        board: 0x04163F, column: 0x07225E, header: 0x0B4DB8, batter: 0xB01E33, accent: 0x6EC1FF, number: 0xA9D4FF,
        position: 0x8FBEF2, today: 0xFFFFFF, line: 0x061029, inning: 0xA9C4EA, runs: 0xFFE14A
    )
    /// 광주: near black, blue number boxes, the batter's row in red, yellow innings, magenta runs.
    public static let gwangju = KboScoreboardPalette(
        board: 0x07090F, column: 0x0D111C, header: 0x1A2A55, batter: 0xB3141F, accent: 0x59A2FF, number: 0xFFFFFF,
        numberBox: 0x1D4FC4, position: 0xA6B4CE, today: 0xFFFFFF, line: 0x05070C, inning: 0xFFE14A, runs: 0xFF5CC8,
        pitcher: 0x8F1420
    )
    /// 창원: navy with pale-blue headers.
    public static let changwon = KboScoreboardPalette(
        board: 0x061A33, column: 0x0A2547, header: 0xCFE3F5, headerText: 0x0A2547, batter: 0x1C5C9E, accent: 0x7CC4F2,
        number: 0xA9D3F2, position: 0x93B9DA, today: 0xFFFFFF, line: 0x051428, inning: 0x93B9DA, runs: 0xFFFFFF
    )
    /// 사직: navy, green positions, yellow figures, red and blue edges.
    public static let sajik = KboScoreboardPalette(
        board: 0x071231, column: 0x0B1A44, header: 0x14296A, batter: 0x1F3F96, accent: 0xFFD93B, number: 0xFFFFFF,
        position: 0x57E0B0, today: 0xFFE14A, line: 0x23262C, inning: 0xB9BEC8, runs: 0xFFE14A, leading: 0xC3172B,
        trailing: 0x1E63C8
    )
    /// 포항: dark blue, with the batter's record on a bright blue panel.
    public static let pohang = KboScoreboardPalette(
        board: 0x0A1020, column: 0x101A33, header: 0x1D3A78, batter: 0x24509F, accent: 0x7FC0FF, number: 0x9CC4FF,
        position: 0x8FAAD0, today: 0xFFFFFF, line: 0x080D1A, inning: 0x9FB4D6, runs: 0xFFE14A, batterPanel: 0x0F55B8
    )
    /// 울산: navy, green positions, yellow figures, blue and red team headers.
    public static let ulsan = KboScoreboardPalette(
        board: 0x081027, column: 0x0C1838, header: 0x1C4FA8, trailingHeader: 0xB01C2A, batter: 0x23418A, accent: 0xFFD93B,
        number: 0xFFFFFF, position: 0x5FDD8C, today: 0xFFE14A, line: 0x15181F, inning: 0xAEB6C4, runs: 0xFFE14A
    )
    /// 청주: red lineup columns on black, yellow positions.
    public static let cheongju = KboScoreboardPalette(
        board: 0x0A0B0F, column: 0x9E2318, header: 0x14235C, batter: 0x4A0D08, accent: 0xFFD93B, number: 0xFFFFFF,
        position: 0xFFE14A, today: 0xFFE14A, line: 0x171B24, inning: 0xDDE3EE, runs: 0xFFFFFF
    )
}
