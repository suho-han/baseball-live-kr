# Baseball LIVE KR

<p align="center">
  <img src="images/logo-concepts/baseball-live-kr-logo-scorecard-korean-baseball-no-bg-symbols.png" alt="Baseball LIVE KR app logo" width="160">
</p>

<p align="center">
  <a href="README.md">한국어</a> · <b>English</b>
</p>

Baseball LIVE KR lets you follow how a game is unfolding without keeping the broadcast running. It surfaces today's KBO game status in always-visible places like widgets, Live Activities, and the menu bar, so you can catch score changes and your team's momentum without opening the app.

Right now we're polishing the macOS experience first — checking game status from the menu bar and a small window. An iOS (iPhone) version, including widgets and Live Activities, is planned next.

## What you can do today

This describes version 0.1.2 for macOS. The screenshots below use a sample game made for testing.

### Follow along easily

- See your team's score right in the menu bar, or another live game when your team isn't playing
- Click the menu bar score for a summary with the inning, count, and runners
- Pick your team to see its games first in the main window and the menu bar

Checking a game from the menu bar:

<img src="images/releases/0.1.2/menubar-score.jpg" alt="Baseball LIVE KR menu bar score and game summary" width="360">

### Follow games

- Browse today's KBO games and per-game scores
- Check the current situation and inning-by-inning score of live games
- See the pitcher, batter, and runners on a picture of the ballpark hosting the game
- Read the result of each at-bat, grouped by inning, under recent plays

macOS app main screen:

<img src="images/releases/0.1.2/main.jpg" alt="Baseball LIVE KR main screen" width="720">

Game detail screen:

<img src="images/releases/0.1.2/live-ballpark.jpg" alt="Baseball LIVE KR live ballpark screen" width="720">

### View records

- Check team standings, winning percentage, games behind, and the last 10 games
- Check the starting pitchers' records for upcoming games

## How to run the app

Download `BaseballLiveKR-0.1.2-macOS.dmg` from [Baseball LIVE KR 0.1.2](https://github.com/suho-han/baseball-live-kr/releases/tag/v0.1.2) on GitHub Releases. It requires macOS 15 or later.

1. Open the `.dmg` file and drag the large `BaseballLiveKR.app` icon on the left into the `Applications` folder on the right.
2. Open `BaseballLiveKR.app` from `Applications`.
3. The 0.1.2 DMG shows the security warning "Apple could not verify 'BaseballLiveKR' is free of malware" on first launch. This is expected because it is an ad-hoc signed build that has not been notarized by Apple.
   1. In the warning dialog, click `Done`. (Do not click `Move to Trash`.)

      <img src="images/error.png" alt="Baseball LIVE KR launch error" width="360">

   2. Open `System Settings` > `Privacy & Security`, then click `Open Anyway` under the `Security` section below. Apple says this button is available for about an hour after the blocked launch attempt.

      <img src="images/settings.png" alt="Baseball LIVE KR settings screen" width="360">

   3. In the confirmation dialog, click `Open Anyway` again and authenticate with your admin password or Touch ID.

   If you prefer the terminal, a single line does the same thing:

   ```bash
   xattr -d com.apple.quarantine /Applications/BaseballLiveKR.app
   ```

4. Click the Baseball LIVE KR icon in the menu bar to check today's games.

If you already have 0.1.1 or later, you can check for and install new versions in the app under `설정` (Settings) > `업데이트` (Update). Version 0.1.0 does not have this feature, so install the new version with the steps above.

To verify the download, also get `BaseballLiveKR-0.1.2-macOS.dmg.sha256` from the same release and compare:

```bash
shasum -a 256 BaseballLiveKR-0.1.2-macOS.dmg
cat BaseballLiveKR-0.1.2-macOS.dmg.sha256
```

## Development & verification

Detailed commands for development, verification, and release preparation live in `docs/dev.md`.

## Roadmap

- Search players and view season records
- Streamline distribution so the macOS app is easier to download and run
- Build a screen to quickly see today's and favorite games on iPhone
- Follow the flow of a game right away through widgets and Live Activities
- Improve data quality so scores and stats stay reliable during live games
- Personalize the experience so you can check your team's games even faster
