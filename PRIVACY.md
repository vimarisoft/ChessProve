# Privacy Policy

**App:** ChessProve
**Developer:** vimarisoft
**Last updated:** 8 December 2026

ChessProve is a chess training app that helps you review your own games, find your mistakes and practice them. This policy explains what data the app handles and where it goes.

## Summary

- ChessProve has **no accounts, no ads and no analytics or crash-reporting services**.
- Everything the app stores stays **on your device**.
- The only network traffic goes to the **public Lichess API**, to download the games you ask for.
- We do not collect, sell or share personal data.

## Data stored on your device

The app keeps the following in a local SQLite database inside its private storage:

- The games you import and the analysis, mistakes and training progress derived from them.

This data is never uploaded to any server operated by the developer. You can delete it at any time by clearing the app's storage in Android settings or by uninstalling the app.

## Network access

The app requests the `INTERNET` permission only to query the public [Lichess](https://lichess.org) API. When you import games:

- The Lichess username you entered is sent to Lichess to request that user's public games.
- Lichess, like any web service, receives your IP address and the technical information included in an ordinary HTTPS request.

The app does not ask you to log in to Lichess and does not store any Lichess access token. How Lichess handles data is described in the [Lichess privacy policy](https://lichess.org/privacy).

## On-device analysis

Chess analysis is performed locally by the bundled engines (Stockfish and Leela Chess Zero). Positions and games are not sent anywhere for analysis.

## Children

ChessProve is not directed at children under 13 and does not knowingly collect personal data from anyone.

## Changes to this policy

If the app's data handling changes, this document will be updated and the "Last updated" date will change. The history of changes is available in this repository.

## Contact

If you have questions about this privacy policy, write to
[vimarisoft@gmail.com](mailto:vimarisoft@gmail.com).

