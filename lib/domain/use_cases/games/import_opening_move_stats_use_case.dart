// domain/use_cases/games/import_opening_move_stats_use_case.dart

import 'package:chess_prove/core/utils/eco_utils.dart';
import 'package:chess_prove/domain/entities/fen_opening_info.dart';
import 'package:chess_prove/domain/repositories/database_repository.dart';
import 'package:chess_prove/domain/repositories/lichess_api_repository.dart';
import 'package:chess_prove/domain/use_cases/games/import_opening_move_stats_params.dart';
import 'package:chess_prove/presentation/opening_improvement/opening_improvement_constants.dart';
import 'package:chess_prove/presentation/shared/l10n.dart';
import 'package:flutter/foundation.dart';

/// Fetches Lichess opening-explorer stats for an ordered list of FENs
/// (typically one game's move sequence) and persists them locally.
///
/// In addition to raw stats, this use case computes and persists an
/// [FenOpeningInfo] row for each FEN — storing the display ECO, opening
/// group, and super-group so downstream screens can show and filter by
/// opening classification without hitting the API.
///
/// ## ECO fallback logic
///
/// The Lichess API returns `globalEco`/`globalName` for positions that are
/// named ECO entries.  For positions deeper than the ECO tree (common after
/// ~move 10), these fields are null.
///
/// To still show a meaningful ECO label for such positions, we propagate the
/// last known ECO forward:
///
/// ```
/// FEN sequence:  pos0   pos1   pos2   pos3   pos4   pos5
/// globalEco:     B20    B20    B23    null   null   null
/// displayEco:    B20    B20    B23    B23    B23    B23   ← propagated
/// ```
///
/// The propagation uses a simple running variable (`_lastKnownEco`,
/// `_lastKnownName`) updated as we walk the FEN list in order.  O(n),
/// zero extra API calls.
///
/// ## Why FENs are walked in order
///
/// The FEN list passed from [ImportGamesFromLichessUseCase] is the ordered
/// sequence of positions in a single game.  Walking them in order guarantees
/// that the "last known ECO" at position N is the ECO of the most recent
/// named position before N — which is exactly the semantically correct
/// fallback (the opening family the game was in before going out of book).
///
/// ## Batch write
///
/// All [FenOpeningInfo] rows for a single call are collected in a list and
/// written in a single batch transaction at the end.  This is significantly
/// faster than one write per FEN and keeps the DB consistent (all-or-nothing).
class ImportOpeningMoveStatsUseCase {
  final LichessApiRepository apiRepo;
  final DatabaseRepository databaseRepo;

  ImportOpeningMoveStatsUseCase({
    required this.apiRepo,
    required this.databaseRepo,
  });

  Future<void> call({
    required List<String> fens,
    ImportOpeningMoveStatsParams? params,
  }) async {
    //TODO we shouldn't be persisting literals to database
    final l10n = currentL10n();
    // ── ECO fallback state ────────────────────────────────────────────────
    //
    // These are updated as we walk the FEN list in order so that when a
    // position has no globalEco we can use the last named ECO seen so far.
    String? lastKnownEco;
    String? lastKnownName;

    // Collect FenOpeningInfo rows to write in a single batch at the end.
    final List<FenOpeningInfo> openingInfos = [];

    for (final fen in fens) {
      // ── 1. Fetch stats from the database. I they are not there, the method
      // fetches them from the Lichess API and persist them to database ──────────────────────────────
      final stats = await databaseRepo.getStats(
        fen: fen,
        speed: params?.speed,
        ratings: params?.ratings,
        since: params?.since,
      );

      // If Lichess returns no data for this position we have left the opening
      // tree.  Stop processing further FENs — they probably will all be empty too.
      // On second thought, we are analyzing Lichess games, so at least 1 game will
      // always be returned.  Stop when we reach a min frequency.
      if (stats.isEmpty || stats[0].globalTotalGames < minFreqInOpeningStats) {
        break;
      }

      // ── 2. Determine display ECO for this FEN ────────────────────────────
      //
      // All stat rows for the same FEN share the same globalEco/globalName,
      // so reading from stats.first is correct.
      final currentGlobalEco = stats.first.globalEco;
      final currentGlobalName = stats.first.globalName;

      // Prefer the API's own ECO for this position; fall back to the last
      // known ECO from a previous position in the sequence.
      final String? displayEco = currentGlobalEco ?? lastKnownEco;
      final String? displayName = currentGlobalName ?? lastKnownName;

      // Advance the running ECO state when a named position is encountered.
      // We only update on a non-null globalEco so that a single unnamed
      // position between two named ones does not reset the fallback.
      if (currentGlobalEco != null) {
        lastKnownEco = currentGlobalEco;
        lastKnownName = currentGlobalName;
      }

      // ── 4. Compute ECO group and super-group ─────────────────────────────
      //
      // eco_utils.dart functions are pure and O(1) — no I/O needed.
      final group = ecoGroup(displayEco, l10n);
      final groupName = ecoGroupName(displayEco, l10n);
      final superGroup = ecoSuperGroup(displayEco);
      final superGroupName = ecoSuperGroupName(displayEco, l10n);

      // ── 5. Accumulate FenOpeningInfo for this FEN ────────────────────────

      openingInfos.add(
        FenOpeningInfo(
          fen: fen,
          displayEco: displayEco,
          displayName: displayName,
          ecoGroup: group,
          ecoGroupName: groupName,
          ecoSuperGroup: superGroup,
          ecoSuperGroupName: superGroupName,
          dateCalculated: DateTime.now().toUtc(),
        ),
      );
    }
    // ── 6. Batch write all FenOpeningInfo rows ────────────────────────────
    //
    // Writing once at the end (rather than inside the loop) reduces the
    // number of transactions from N to 1 and avoids partial writes if the
    // loop is interrupted.
    if (openingInfos.isNotEmpty) {
      for (final info in openingInfos.take(3)) {
        debugPrint(
          '  fen: ${info.fen.substring(0, 20)} eco: ${info.displayEco}',
        );
      }
      await databaseRepo.saveFenOpeningInfos(openingInfos);
    }
  }
}
