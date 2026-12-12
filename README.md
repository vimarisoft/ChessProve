# ChessProve

**Improve your chess.**

Turn the mistakes in your [Lichess](https://lichess.org) games into training.

ChessProve imports your games, already analyzed by Lichess, and looks at all of them together: it finds your blunders and missed opportunities, groups them by type of error and builds exercises from your own positions.

> ChessProve is an independent project and is not affiliated with Lichess.

> **Beta.** Local data may be erased when the app updates, so you may have to import your games again.

## Screenshots

<table>
  <tr>
    <td><img src="fastlane/metadata/android/en-US/images/phoneScreenshots/01_home.png" width="200" alt="Home"></td>
    <td><img src="fastlane/metadata/android/en-US/images/phoneScreenshots/02_import.png" width="200" alt="Import"></td>
    <td><img src="fastlane/metadata/android/en-US/images/phoneScreenshots/03_games.png" width="200" alt="Games"></td>
    <td><img src="fastlane/metadata/android/en-US/images/phoneScreenshots/04_review_list.png" width="200" alt="Blunder Review list"></td>
  </tr>
  <tr>
    <td><img src="fastlane/metadata/android/en-US/images/phoneScreenshots/05_review_detail.png" width="200" alt="Blunder Review detail"></td>
    <td><img src="fastlane/metadata/android/en-US/images/phoneScreenshots/06_blunder_trainer.png" width="200" alt="Blunder Trainer"></td>
    <td><img src="fastlane/metadata/android/en-US/images/phoneScreenshots/07_habit_trainer.png" width="200" alt="Habit Trainer"></td>
    <td><img src="fastlane/metadata/android/en-US/images/phoneScreenshots/08_stats.png" width="200" alt="Statistics"></td>
  </tr>
</table>

On tablets the app uses two columns:

<img src="fastlane/metadata/android/en-US/images/tenInchScreenshots/09_review_master_detail.png" width="480" alt="Blunder Review on a tablet">
<img src="fastlane/metadata/android/en-US/images/tenInchScreenshots/10_stats_2.png" width="480" alt="Statistics on a tablet">


## Features

- **Game import.** Fetches your analyzed games from the public Lichess API (no
  Lichess login needed) and stores them locally on the device.
- **Blunder review.** Browse blunders and missed opportunities across all your
  games, not just one at a time. Filter them, analyze them with Stockfish,
  mark them as reviewed.
- **Blunder trainer.** Exercises made from your own positions: decide whether
  a move was a blunder or not.
- **Habit trainer.** Play  against an engine opponent (Stockfish, or
  Lc0 with Maia networks) to build better habits, like guessing the opponent's 
  threats.
- **Error classification.** Each mistake is tagged by type, including tactical
  themes, so you can see what you actually need to work on.
- **Suggestions.** The home screen proposes what to train next, based on your
  most recent mistakes.
- **Statistics** about the types of errors you make.
- **Phones and tablets**, light and dark theme, and a layout that adapts from
  phones to tablets.
- **Opening improvement (experimental, not in releases yet).** Finds positions
  where Lichess opening statistics show a move with a better win rate than the
  one you played. It needs a Lichess API token, so it is off by default.


## Install

- **Google Play:** coming soon.
- **GitHub:** download the APK from the [Releases](https://github.com/vimarisoft/ChessProve/releases) page. Requires Android 7.0 or later.

## Build from source

You need Flutter with Dart SDK `^3.11` and the Android SDK.

```bash
git clone https://github.com/vimarisoft/ChessProve.git
cd ChessProve
flutter pub get
flutter gen-l10n
dart run build_runner build 
flutter run
```


## Tech stack

- Flutter and Dart, with a clean architecture split into presentation, domain
  and data layers.
- State management with Riverpod 3 and its code generation annotations.
- Local storage with Drift (SQLite).
- Navigation with go_router and HTTP with dio.
- Chess logic and board with `dartchess` and `chessground`.
- Engines with `multistockfish` (Stockfish) and `lc0` (Lc0), both running
  in-process through FFI.
- Charts with `fl_chart`.

## Project structure

```text
lib/
  core/            Routing and shared utilities.
  data/            Local database (Drift), engine clients, Lichess API client,
                   mappers and repository implementations.
  domain/          Entities, repository interfaces, classifiers and use cases.
  presentation/    Screens, widgets, notifiers and theme, one folder per feature.
  l10n/            English and Spanish strings.
test/              Unit and widget tests.
integration_test/  Engine integration tests.
```

## Acknowledgements

- [Lichess](https://lichess.org) ,the superb free/libre open-source chess application, for the games and the API.
- [Stockfish](https://stockfishchess.org) and
  [Lc0](https://github.com/LeelaChessZero/lc0) for the engines.
- The [Maia Chess](https://github.com/CSSLab/maia-chess) project of the
  University of Toronto CSSLab for the human-like networks.
- `dartchess` and `chessground`, from the Lichess project.
- [lichess-puzzler](https://github.com/ornicar/lichess-puzzler) ported to Dart in [Chess-line-tagger](https://github.com/vimarisoft/chess_line_tagger),  for the tactical tagging of blunders.

## AI assistance

ChessProve was conceived and designed by its author.
Along the way, AI assistants were valuable collaborators: many thanks to
[Claude](https://claude.ai) (Anthropic) and [DeepSeek](https://www.deepseek.com)
for the design discussions and for the help writing and reviewing code, which
the author reviews and maintains.

## Privacy

There is no account. Your games and results stay on your device, and the only network access is to the public Lichess API. See [PRIVACY.md](PRIVACY.md).

## License

ChessProve is free software licensed under the
[GNU Affero General Public License v3.0](LICENSE) (AGPL-3.0-only). The
third-party components it includes and their licenses are listed in
[NOTICE](NOTICE).