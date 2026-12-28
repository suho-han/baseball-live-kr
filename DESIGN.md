# Baseball LIVE KR Design System

## 1. Atmosphere & Identity

Baseball LIVE KR feels like a compact game-day command center: glassy, live, and information-dense without becoming noisy. The signature is broadcast glass over a deep blue-black field in dark mode and a crisp stadium-paper surface in light mode, with team colors used as sharp identity accents.

## 2. Color

### Palette

| Role | Token | Light | Dark | Usage |
|------|-------|-------|------|-------|
| Surface/primary | `KboColorToken.backgroundPrimary` | #F0F0F0 | #171717 | Main app background |
| Surface/app top | `KboColorToken.appBackgroundTop` | #F5F5F5 | #1A1A1A | Top of app gradient |
| Surface/app primary | `KboColorToken.appBackgroundPrimary` | #F0F0F0 | #171717 | Main app gradient |
| Surface/app secondary | `KboColorToken.appBackgroundSecondary` | #EBEBEB | #141414 | Bottom/deep background |
| Surface/scoreboard spotlight | `KboColorToken.scoreboardSpotlightSurface` | white | white | Game detail scoreboard center band |
| Surface/card | `KboColorToken.surfaceCard` | #FFFFFF | #242424 | Cards and panels |
| Surface/elevated | `KboColorToken.surfaceElevated` | #FFFFFF | #2C2C2C | Elevated panels |
| Surface/featured game | `KboColorToken.featuredGameBase` | #1B1E26 | #14161C | Opaque base under the featured game's team lights |
| Text/primary | `KboColorToken.textPrimary` | rgb(13, 23, 33) | white | Headlines and high-emphasis labels |
| Text/secondary | `KboColorToken.textSecondary` | #696969 | #A3A3A3 | Supporting labels |
| Text/muted | `KboColorToken.textMuted` | rgb(115, 130, 150) 58% | white 58% | Muted metadata |
| Text/scoreboard primary | `KboColorToken.scoreboardSpotlightTextPrimary` | rgb(13, 23, 33) | rgb(13, 23, 33) | Text on the scoreboard spotlight band |
| Text/scoreboard secondary | `KboColorToken.scoreboardSpotlightTextSecondary` | rgb(69, 87, 107) 82% | rgb(69, 87, 107) 82% | Supporting text on the scoreboard spotlight band |
| Accent/blue | `KboSemanticColorToken.accentBlue` | rgb(46, 122, 255) | rgb(46, 122, 255) | Active controls and focus |
| Accent/mint | `KboSemanticColorToken.accentMint` | rgb(36, 199, 163) | rgb(36, 199, 163) | Positive live context |
| Status/live | `KboColorToken.statusLive` | rgb(255, 87, 66) | rgb(255, 87, 66) | Live and destructive emphasis |
| Status/scheduled | `KboColorToken.statusScheduled` | rgb(69, 176, 245) | rgb(69, 176, 245) | Scheduled and informational status |
| Status/final | `KboColorToken.statusFinal` | rgb(148, 163, 186) | rgb(148, 163, 186) | Final/neutral status |
| Status/delayed | `KboColorToken.statusDelayed` | rgb(255, 191, 56) | rgb(255, 191, 56) | Warning/delayed status |
| Team primary | `TeamColorPalette.*Primary` | team-specific | team-specific | Team badges, accents, and highlights |
| Broadcast/board | `KboColorToken.broadcastBoard` | rgb(11, 14, 19) | rgb(11, 14, 19) | Score bug, field tags, and linescore on the live ballpark |
| Scoreboard | `KboScoreboardPalette` | fixed, one set per park | same | Park scoreboards under the ballpark; values live in the token file |
| Broadcast/runner | `KboColorToken.broadcastRunner` | rgb(255, 200, 46) | rgb(255, 200, 46) | Occupied bases, side at bat, current inning |
| Broadcast/count | `KboColorToken.broadcastBall` / `broadcastStrike` / `broadcastOut` | green / amber / red | same | B-S-O lamps |

### Rules

- The app supports dark, light, and system appearance. New background, text, card, border, and glass colors must resolve through tokens rather than fixed `Color.white` or `Color.black`.
- Team colors may be used as badge fill, stroke, text, or gradients. If a team primary color is dark, place white text on it for contrast.
- Fixed white or black is allowed only as an intentional contrast color on saturated accent/team/status fills, not as app background or body text.
- The game detail scoreboard may use `KboColorToken.scoreboardSpotlightSurface` as an intentional white center band, but text on that band must use the paired scoreboard spotlight text tokens rather than adaptive body text tokens.
- Surfaces step up from the page: page, card, then elevated. Keep the page gradient shallow so a card stands out equally at the top and the bottom. Use opaque card fills, not card colors with reduced opacity.
- New colors belong in Swift token files first, then this document.

## 3. Typography

### Scale

| Level | Size | Weight | Line Height | Tracking | Usage |
|-------|------|--------|-------------|----------|-------|
| Caption | 11pt | medium | system | 0 | Tiny labels |
| Footnote | 13pt | medium | system | 0 | Metadata and compact controls |
| Body | 15pt | regular | system | 0 | Default content |
| Headline | 17pt | semibold | system | 0 | Team names and card labels |
| Score/compact | 24pt | bold | system | 0 | Compact score displays |
| Score/large | 36pt | heavy | system | 0 | Main score displays |
| Menu bar compact | 13pt | bold | system | 0 | Menu bar surfaces |

### Font Stack

- Primary: SF Pro / system font through `Font.system`.
- Mono: system monospaced digits when a component specifically needs tabular alignment.

### Rules

- Use `KboTypographyToken` and `kboFontScale` for scalable text.
- Keep compact panels at body/headline scale; reserve score sizes for game score emphasis.

## 4. Spacing & Layout

### Base Unit

All spacing derives from a 4pt base.

| Token | Value | Usage |
|-------|-------|-------|
| `KboSpacingToken.xSmall` | 4pt | Tight icon-to-label spacing |
| `KboSpacingToken.small` | 8pt | Inline groups and badge padding |
| `KboSpacingToken.medium` | 12pt | Compact card rhythm |
| `KboSpacingToken.large` | 16pt | Standard card padding |
| `KboSpacingToken.xLarge` | 20pt | Comfortable section spacing |
| `KboSpacingToken.xxLarge` | 24pt | Major card spacing |

### Grid

- Layouts are SwiftUI adaptive stacks and grids rather than a fixed web grid.
- Menu bar and dashboard surfaces prioritize stable compact widths and no text overlap.

### Rules

- Use spacing tokens for reusable components.
- One-off layout constants must stay multiples of 4pt unless they match a platform control metric.

### Corner Radius

| Token | Value | Usage |
|-------|-------|-------|
| `KboRadiusToken.xSmall` | 4pt | Marks inside a tile |
| `KboRadiusToken.small` | 6pt | Status tags, chips, small buttons, tiles inside a card |
| `KboRadiusToken.medium` | 8pt | Standalone buttons, team badges, icon tiles |
| `KboRadiusToken.large` | 10pt | Cards, panels, tables, the ballpark block |

- Follows Apple's guidance for dense Mac layouts: compact controls are rounded rectangles, not capsules, and a nested shape has a smaller radius than its container (parent radius minus padding where the padding is small, as in the settings tab bar: 10 - 4 = 6).
- Always use `style: .continuous`. Do not write radius numbers in views.

## 5. Components

### TeamBadgeView

- Structure: white team logo token plus short team name in a rounded rectangle (`KboRadiusToken.medium`). The token radius scales with its size (22%).
- Variants: normal and highlighted.
- Spacing: `KboSpacingToken.small` horizontal/inline spacing, 6pt vertical compact padding.
- States: normal and highlighted differ by fill opacity and stroke width.
- Accessibility: token glyph color matches the token border color, and the glyph outline matches the token interior color; all tokens render as centered text for consistent shape balance.
- Motion: no intrinsic motion.

### KboGlassPanel

- Structure: content on a material-backed rounded rectangle.
- Variants: card, elevated, control, navigation.
- Spacing: supplied by caller.
- States: honors reduce-transparency with opaque fallback surfaces.
- Accessibility: border and tint must remain visible on dark backgrounds.
- Motion: no intrinsic motion.

### LiveBallparkView

- Structure: rendered night ballpark (2:1) with a score bug top-left, runner rings and player tags placed on the field through `LiveBallparkAnchors`, and the park's own scoreboard (`ParkScoreboard`) attached directly underneath. Matchup and recent play follow as ruled tables, not cards. The matchup table shows only what the board does not: no count, ERA, WHIP, average, home runs, RBI or OPS.
- Surfaces: opaque `broadcastBoard` fills with 2-3pt corners and 1pt rules. No glass, gradient fills, or capsules in this panel.
- Typography: system font, condensed width with tabular digits for scores, innings, and counts.
- Color: team color only as narrow bars; near-black team colors switch to an off-white mark on the board. Amber marks runners, the side at bat, and the current inning.
- Scoreboard: `ParkScoreboardStyle` picks the layout and `KboScoreboardPalette` the colors per park, following photos of the real boards: where the linescore sits, which side each lineup is on, lineup or fielders, and lamps, digits or tiles for the count. 잠실 follows the home club. 잠실(임시) is an estimate, and 수원 follows a 2015 photo. Boards that show fielders put the visitors on the left and the home club on the right, and the side in the field shows its fielders. Parks without a style use `neutral`.
- Screens in the picture: during a game `ParkScreenBoard` composes the park's own scoreboard screens like the real boards, at the corners listed in `ballparks.json`. `ParkScoreboardStyle.Screen` names the composition: 광주 (record grid), 문학 (one wide panel) and 대전 (large portrait) follow photos Suho supplied; the others follow photos found on the web, and only looked at: 잠실 puts both players side by side, 청주 a portrait beside the field, the rest one portrait between two columns. Screens under 24pt tall, or without lineups, show the player and the linescore; very flat ones (포항) the linescore only, and small square ones a portrait. 잠실(임시) keeps the rendered board, since seats hide it.
- Player portraits on those screens are a drawn figure without a face, in the club's colors: a helmet for a batter, a cap for a pitcher. Never use photos or likenesses.
- Scoreboard limits: no club logos, photos, advertisements or sponsor names. Side columns need 680pt; narrower windows show the linescore and the middle only. A value the feed doesn't have is left out, never filled in.
- Count: `B-S` in the score bug, and B/S/O in that order on the scoreboard. It is not repeated below.
- Artwork: generated per park from `design/ballpark/parks/*.json`; the image is chosen by the game venue through `ballparks.json`, with a generic park as fallback. See `design/ballpark/README.md`.
- Other states: scheduled and final games reuse the same hero and bug (start time and starters, or final score and decisions) with `PregameBoard` or `ParkLinescore` in the park's colors attached. Supporting detail uses `RuledKeyValueSection`, `RuledListSection`, and `RuledTextSection` instead of cards.
- Motion: no intrinsic motion.

### Settings

- Structure: `SettingsPage` holds `SettingsSection` cards; each card is a list of `SettingsRow` (title, optional detail, trailing control) split by `SettingsDivider`. The team tab keeps its own card grid.
- Tabs: order and labels come only from `AppSettingsTab` (team first, server last). Do not repeat labels in the views.
- Wording: plain Korean for app users. Preset names, URLs, and "backend" stay out of the screen.
- States: status uses `SettingsStatusText` (icon plus words), and failures explain the next step in the row detail.

### Team Glow

- Structure: `TeamGlow` is a radial light in the team color that fades from one corner with an eased falloff. `TeamMatchupBackground` puts the away team at the top left and the home team at the bottom right over opaque `featuredGameBase`, with a faint highlight on top and a darker bottom.
- Usage: featured game card (strength 0.85), my-team card (0.34, one corner), and game detail page tint (`TeamMatchupPageTint`, 0.20).
- Color: always `TeamColorResolver.glowColor(forTeamID:)`. It brightens navy, maroon, and black team colors within the same hue so they read as light. Borders and badges keep the plain team color.
- Accessibility: text on the featured card is white at 78% or more in both appearances. Do not raise the strengths without checking the red teams.

## 6. Motion & Interaction

### Timing

| Type | Duration | Easing | Usage |
|------|----------|--------|-------|
| Micro | 0.16s | snappy | Button press and immediate feedback |
| Standard | 0.28s | smooth | Section reveal |
| Score change | 0.24s | spring, 0.18 bounce | Score updates |
| Live pulse | 1.1s | ease-in-out repeat | Live status pulse |

### Rules

- Use `KboMotionToken` for reusable motion.
- Prefer opacity and transform changes; avoid animating layout.
- Respect platform accessibility settings such as reduce transparency.

## 7. Depth & Surface

### Strategy

Mixed: native SwiftUI materials plus tonal gradients, subtle borders, and restrained shadows.

| Level | Token | Usage |
|-------|-------|-------|
| Card | `KboGlassPanelStyle.card` | Default game and metric cards |
| Elevated | `KboGlassPanelStyle.elevated` | Featured or primary cards |
| Control | `KboGlassPanelStyle.control` | Compact controls |
| Navigation | `KboGlassPanelStyle.navigation` | Navigation surfaces |

### Rules

- Glass panels use `KboGlassToken` material, tint, border, and shadow helpers.
- Team badges use team-color fills and strokes, not generic card borders.
