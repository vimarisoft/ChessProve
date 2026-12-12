// data/mappers/opening_improvement_move_mappers.dart

import 'package:chess_prove/data/datasources/local/daos/opening_improvement_dao.dart';
import 'package:chess_prove/domain/entities/opening_improvement_move.dart';

/// Mapper from the raw [OpeningImprovementRow] produced by
/// [OpeningImprovementDao.getImprovementMoves] to the domain entity
/// [OpeningImprovementMove].
///
/// ## Why this file exists
///
/// Previously the mapping logic lived as a private `_toDomain` method inside
/// [DatabaseRepositoryImpl].  Extracting it here:
///   - Follows the consistent pattern used by every other entity in the app
///     (see `opening_move_stat_mappers.dart`, `game_move_mappers.dart`, etc.).
///   - Makes the mapping independently testable.
///   - Removes clutter from the repository, which should only orchestrate —
///     not map.
///
/// ## ECO fields
///
/// [OpeningImprovementRow] now optionally carries ECO classification fields
/// sourced from a LEFT JOIN against [FenOpeningInfos] in the DAO query.
/// All ECO fields are nullable because:
///   - The LEFT JOIN returns NULLs when no [FenOpeningInfo] row exists yet.
///   - Even when a row exists, [displayEco] etc. may themselves be null for
///     positions outside the standard ECO tree.
extension OpeningImprovementRowMapper on OpeningImprovementRow {
  /// Maps this raw DAO result row to the domain [OpeningImprovementMove].
  OpeningImprovementMove toDomain() => OpeningImprovementMove(
    fenBefore: fenBefore,
    playedSan: playedSan,
    playedUci: playedUci,
    occurrences: occurrences,
    userIsWhite: userIsWhite,
    playedWhite: playedWhite,
    playedDraws: playedDraws,
    playedBlack: playedBlack,
    bestWinPct: bestWinPct,
    bestMoveUci: bestMoveUci,
    bestMoveSan: bestMoveSan,
    // ECO fields — null when no FenOpeningInfo exists for this FEN.
    displayEco: displayEco,
    displayName: displayName,
    ecoGroup: ecoGroup,
    ecoGroupName: ecoGroupName,
    ecoSuperGroup: ecoSuperGroup,
    ecoSuperGroupName: ecoSuperGroupName,
  );
}
