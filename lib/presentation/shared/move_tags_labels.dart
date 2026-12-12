import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/l10n/app_localizations.dart';

extension MoveTagCategoryUi on MoveTagCategory {
  String label(AppLocalizations l10n) => switch (this) {
    MoveTagCategory.origin => l10n.tagCategoryOrigin,
    MoveTagCategory.materialLoss => l10n.tagCategoryMaterialLoss,
    MoveTagCategory.advantage => l10n.tagCategoryAdvantage,
    MoveTagCategory.clockSituation => l10n.clock,
    MoveTagCategory.thinkTime => l10n.tagCategoryThinkTime,
    MoveTagCategory.tacticalTheme => l10n.tagCategoryTacticalTheme,
    MoveTagCategory.endgameType => l10n.tagCategoryEndgameType,
  };

  IconData get icon => switch (this) {
    MoveTagCategory.origin => Icons.category_outlined,
    MoveTagCategory.materialLoss => Icons.front_hand_outlined,
    MoveTagCategory.advantage => Icons.balance,
    MoveTagCategory.clockSituation => Icons.timer_outlined,
    MoveTagCategory.thinkTime => Icons.hourglass_empty,
    MoveTagCategory.tacticalTheme => Icons.extension_outlined,
    MoveTagCategory.endgameType => Icons.flag_outlined,
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// Tactical subgroups
// ─────────────────────────────────────────────────────────────────────────────

/// Subgroup within [MoveTagCategory.tacticalTheme], mirroring the Lichess
/// `ThemeGroup` taxonomy without coupling the presentation layer to
/// `chess_tagger`. Only the groups that contain tactical themes are listed.
///
/// [notEmitted] gathers the tags the classifier never produces
/// (`MoveTagKind.isEmitted`); the UI skips this group entirely.
enum TacticalGroup {
  motifs,
  advanced,
  mates,
  mateThemes,
  specialMoves,
  notEmitted,
}

extension TacticalGroupUi on TacticalGroup {
  String label(AppLocalizations l10n) => switch (this) {
    TacticalGroup.motifs => l10n.tagGroupMotifs,
    TacticalGroup.advanced => l10n.tagGroupAdvanced,
    TacticalGroup.mates => l10n.tagGroupMates,
    TacticalGroup.mateThemes => l10n.tagGroupMateThemes,
    TacticalGroup.specialMoves => l10n.tagGroupSpecialMoves,
    TacticalGroup.notEmitted => l10n.tagGroupNotEmitted,
  };
}

const Map<MoveTag, TacticalGroup> _tacticalGroups = {
  // motifs
  MoveTag.tacticalAdvancedPawn: TacticalGroup.advanced,
  MoveTag.tacticalAttackingF2F7: TacticalGroup.advanced,
  MoveTag.tacticalCapturingDefender: TacticalGroup.motifs,
  MoveTag.tacticalDiscoveredAttack: TacticalGroup.motifs,
  MoveTag.tacticalDoubleCheck: TacticalGroup.motifs,
  MoveTag.tacticalExposedKing: TacticalGroup.advanced,
  MoveTag.tacticalFork: TacticalGroup.motifs,
  MoveTag.tacticalHangingPiece: TacticalGroup.motifs,
  MoveTag.tacticalKingsideAttack: TacticalGroup.advanced,
  MoveTag.tacticalPin: TacticalGroup.motifs,
  MoveTag.tacticalQueensideAttack: TacticalGroup.advanced,
  MoveTag.tacticalSacrifice: TacticalGroup.advanced,
  MoveTag.tacticalSkewer: TacticalGroup.motifs,
  MoveTag.tacticalTrappedPiece: TacticalGroup.motifs,
  // advanced
  MoveTag.tacticalAttraction: TacticalGroup.advanced,
  MoveTag.tacticalClearance: TacticalGroup.advanced,
  MoveTag.tacticalCollinearMove: TacticalGroup.advanced,

  MoveTag.tacticalDeflection: TacticalGroup.advanced,
  MoveTag.tacticalInterference: TacticalGroup.advanced,
  MoveTag.tacticalIntermezzo: TacticalGroup.advanced,

  MoveTag.tacticalXRayAttack: TacticalGroup.advanced,
  // mates
  MoveTag.tacticalMate: TacticalGroup.mates,
  MoveTag.tacticalMateIn1: TacticalGroup.mates,
  MoveTag.tacticalMateIn2: TacticalGroup.mates,
  MoveTag.tacticalMateIn3: TacticalGroup.mates,
  MoveTag.tacticalMateIn4: TacticalGroup.mates,
  MoveTag.tacticalMateIn5: TacticalGroup.mates,
  // mateThemes
  MoveTag.tacticalAnastasiaMate: TacticalGroup.mateThemes,
  MoveTag.tacticalArabianMate: TacticalGroup.mateThemes,
  MoveTag.tacticalBackRankMate: TacticalGroup.mateThemes,
  MoveTag.tacticalBodenMate: TacticalGroup.mateThemes,
  MoveTag.tacticalDoubleBishopMate: TacticalGroup.mateThemes,
  MoveTag.tacticalDovetailMate: TacticalGroup.mateThemes,
  MoveTag.tacticalHookMate: TacticalGroup.mateThemes,
  MoveTag.tacticalSmotheredMate: TacticalGroup.mateThemes,
  // specialMoves
  MoveTag.tacticalCastling: TacticalGroup.specialMoves,
  MoveTag.tacticalEnPassant: TacticalGroup.specialMoves,
  MoveTag.tacticalPromotion: TacticalGroup.specialMoves,
  MoveTag.tacticalUnderPromotion: TacticalGroup.specialMoves,
};

extension MoveTagTacticalGroupUi on MoveTag {
  /// The subgroup of a [MoveTagCategory.tacticalTheme] tag, null for tags
  /// in other categories.
  TacticalGroup? get tacticalGroup {
    if (category != MoveTagCategory.tacticalTheme) return null;
    return isEmitted ? _tacticalGroups[this] : TacticalGroup.notEmitted;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Labels
// ─────────────────────────────────────────────────────────────────────────────

extension MoveTagUi on MoveTag {
  bool get highlighted => switch (category) {
    MoveTagCategory.tacticalTheme when this == MoveTag.tacticalUnclassified =>
      false,
    MoveTagCategory.tacticalTheme => true,
    MoveTagCategory.thinkTime when this == MoveTag.thinkLong => true,
    MoveTagCategory.advantage when this == MoveTag.advantageClearlyWinning =>
      true,
    MoveTagCategory.materialLoss when this == MoveTag.lossNone => false,
    MoveTagCategory.materialLoss when this == MoveTag.lossUndetermined => false,
    MoveTagCategory.materialLoss => true,
    MoveTagCategory.clockSituation when this == MoveTag.clockComfortable =>
      true,
    MoveTagCategory.endgameType when this == MoveTag.endgameUnclassified =>
      false,

    MoveTagCategory.endgameType => true,
    _ => false,
  };
  String chipLabel(AppLocalizations l10n) => switch (this) {
    // origin
    MoveTag.originOwn => l10n.tagOriginOwn,
    MoveTag.originOpponentErrorMissed => l10n.missedOpportunity,
    MoveTag.originUnclassified => l10n.unclassified,
    // materialLoss
    MoveTag.lossInOneMove => l10n.tagLossInOneMove,
    MoveTag.lossInTwoMoves => l10n.tagLossInTwoMoves,
    MoveTag.lossInThreeMoves => l10n.tagLossInThreeMoves,
    MoveTag.lossNone => l10n.tagLossNone,
    MoveTag.lossUndetermined => l10n.undetermined,
    // advantage
    MoveTag.advantageClearlyWinning => l10n.tagAdvantageClearlyWinning,
    MoveTag.advantageBetter => l10n.tagAdvantageBetter,
    MoveTag.advantageEqual => l10n.tagAdvantageEqual,
    MoveTag.advantageWorse => l10n.tagAdvantageWorse,
    MoveTag.advantageClearlyLosing => l10n.tagAdvantageClearlyLosing,
    MoveTag.advantageUndetermined => l10n.undetermined,
    // clockSituation
    MoveTag.clockCritical => l10n.tagClockCritical,
    MoveTag.clockLow => l10n.tagClockLow,
    MoveTag.clockComfortable => l10n.tagClockComfortable,
    MoveTag.clockUnknown => l10n.undetermined,
    // thinkTime
    MoveTag.thinkInstant => l10n.tagThinkInstant,
    MoveTag.thinkNormal => l10n.tagThinkNormal,
    MoveTag.thinkLong => l10n.tagThinkLong,
    MoveTag.thinkUnknown => l10n.undetermined,
    // tacticalTheme: motifs
    MoveTag.tacticalAdvancedPawn => l10n.tagTacticalAdvancedPawn,
    MoveTag.tacticalAttackingF2F7 => l10n.tagTacticalAttackingF2F7,
    MoveTag.tacticalCapturingDefender => l10n.tagTacticalCapturingDefender,
    MoveTag.tacticalDiscoveredAttack => l10n.tagTacticalDiscoveredAttack,
    MoveTag.tacticalDoubleCheck => l10n.tagTacticalDoubleCheck,
    MoveTag.tacticalExposedKing => l10n.tagTacticalExposedKing,
    MoveTag.tacticalFork => l10n.tagTacticalFork,
    MoveTag.tacticalHangingPiece => l10n.tagTacticalHangingPiece,
    MoveTag.tacticalKingsideAttack => l10n.tagTacticalKingsideAttack,
    MoveTag.tacticalPin => l10n.tagTacticalPin,
    MoveTag.tacticalQueensideAttack => l10n.tagTacticalQueensideAttack,
    MoveTag.tacticalSacrifice => l10n.tagTacticalSacrifice,
    MoveTag.tacticalSkewer => l10n.tagTacticalSkewer,
    MoveTag.tacticalTrappedPiece => l10n.tagTacticalTrappedPiece,
    // tacticalTheme: advanced
    MoveTag.tacticalAttraction => l10n.tagTacticalAttraction,
    MoveTag.tacticalClearance => l10n.tagTacticalClearance,
    MoveTag.tacticalCollinearMove => l10n.tagTacticalCollinearMove,
    MoveTag.tacticalDefensiveMove => l10n.tagTacticalDefensiveMove,
    MoveTag.tacticalDeflection => l10n.tagTacticalDeflection,
    MoveTag.tacticalInterference => l10n.tagTacticalInterference,
    MoveTag.tacticalIntermezzo => l10n.tagTacticalIntermezzo,
    MoveTag.tacticalQuietMove => l10n.tagTacticalQuietMove,
    MoveTag.tacticalXRayAttack => l10n.tagTacticalXRayAttack,
    // tacticalTheme: mates
    MoveTag.tacticalMate => l10n.tagTacticalMate,
    MoveTag.tacticalMateIn1 => l10n.tagTacticalMateIn1,
    MoveTag.tacticalMateIn2 => l10n.tagTacticalMateIn2,
    MoveTag.tacticalMateIn3 => l10n.tagTacticalMateIn3,
    MoveTag.tacticalMateIn4 => l10n.tagTacticalMateIn4,
    MoveTag.tacticalMateIn5 => l10n.tagTacticalMateIn5,
    // tacticalTheme: mateThemes
    MoveTag.tacticalAnastasiaMate => l10n.tagTacticalAnastasiaMate,
    MoveTag.tacticalArabianMate => l10n.tagTacticalArabianMate,
    MoveTag.tacticalBackRankMate => l10n.tagTacticalBackRankMate,
    MoveTag.tacticalBodenMate => l10n.tagTacticalBodenMate,
    MoveTag.tacticalDoubleBishopMate => l10n.tagTacticalDoubleBishopMate,
    MoveTag.tacticalDovetailMate => l10n.tagTacticalDovetailMate,
    MoveTag.tacticalHookMate => l10n.tagTacticalHookMate,
    MoveTag.tacticalSmotheredMate => l10n.tagTacticalSmotheredMate,
    // tacticalTheme: specialMoves
    MoveTag.tacticalCastling => l10n.tagTacticalCastling,
    MoveTag.tacticalEnPassant => l10n.tagTacticalEnPassant,
    MoveTag.tacticalPromotion => l10n.tagTacticalPromotion,
    MoveTag.tacticalUnderPromotion => l10n.tagTacticalUnderPromotion,
    // tacticalTheme: not emitted
    MoveTag.tacticalZugzwang => l10n.tagTacticalZugzwang,
    MoveTag.tacticalAdvantage => l10n.tagTacticalAdvantage,
    MoveTag.tacticalCrushing => l10n.tagTacticalCrushing,
    MoveTag.tacticalEquality => l10n.tagTacticalEquality,
    MoveTag.tacticalLong => l10n.tagTacticalLong,
    MoveTag.tacticalOneMove => l10n.tagTacticalOneMove,
    MoveTag.tacticalShort => l10n.tagTacticalShort,
    MoveTag.tacticalVeryLong => l10n.tagTacticalVeryLong,
    // tacticalTheme: unclassified sentinel
    MoveTag.tacticalUnclassified => l10n.tagTacticalUnclassified,

    // endgameType
    MoveTag.endgameBishop => l10n.tagEndgameBishop,
    MoveTag.endgameKnight => l10n.tagEndgameKnight,
    MoveTag.endgamePawn => l10n.tagEndgamePawn,
    MoveTag.endgameQueen => l10n.tagEndgameQueen,
    MoveTag.endgameQueenRook => l10n.tagEndgameQueenRook,
    MoveTag.endgameRook => l10n.tagEndgameRook,
    // endgameType: unclassified sentinel
    MoveTag.endgameUnclassified => l10n.tagEndgameUnclassified,
  };
}

extension MoveTagBadgeUi on MoveTag {
  /// Short text for the compact badge; null when the tag adds nothing to it.
  String? badgeLabel(AppLocalizations l10n) {
    // Multi-occurrence categories reuse chipLabel so we do not duplicate
    // ~50 switch cases here.
    if (category == MoveTagCategory.tacticalTheme ||
        category == MoveTagCategory.endgameType) {
      return chipLabel(l10n);
    }

    return switch (this) {
      MoveTag.originOwn => l10n.tagShortOriginOwn,
      MoveTag.originOpponentErrorMissed => l10n.missedOpportunity,
      MoveTag.originUnclassified => l10n.unclassified,
      MoveTag.lossInOneMove => l10n.tagShortLossInOneMove,
      MoveTag.lossInTwoMoves => l10n.tagShortLossInTwoMoves,
      MoveTag.lossInThreeMoves => l10n.tagShortLossInThreeMoves,
      MoveTag.advantageClearlyWinning => l10n.tagShortAdvantageClearlyWinning,
      MoveTag.clockCritical => l10n.tagShortClockCritical,
      MoveTag.thinkInstant => l10n.tagShortThinkInstant,
      // All remaining single-occurrence tags have no useful compact badge.
      _ => null,
    };
  }
}
