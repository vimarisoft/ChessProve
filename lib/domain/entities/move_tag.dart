// domain/entities/move_tag.dart

/// Dimensions along which an analyzed move is classified.
/// A classified move receives at most one tag per category, except
/// [MoveTagCategory.tacticalTheme], which may carry several (one per
/// detected tactical motif).
enum MoveTagCategory {
  origin,
  tacticalTheme,
  materialLoss,
  advantage,
  clockSituation,
  thinkTime,
  endgameType,
}

/// Every value a classifier can assign. Names are persisted as text, so they
/// must stay unique across categories and should not be renamed lightly.
enum MoveTag {
  // ── origin: who is responsible for the position that led to the error ──
  originOwn(MoveTagCategory.origin),
  originOpponentErrorMissed(MoveTagCategory.origin),
  originUnclassified(MoveTagCategory.origin),

  // ── materialLoss ──
  lossInOneMove(MoveTagCategory.materialLoss),
  lossInTwoMoves(MoveTagCategory.materialLoss),
  lossInThreeMoves(MoveTagCategory.materialLoss),
  lossNone(MoveTagCategory.materialLoss),
  lossUndetermined(MoveTagCategory.materialLoss),

  // ── advantage ──
  advantageClearlyWinning(MoveTagCategory.advantage),
  advantageBetter(MoveTagCategory.advantage),
  advantageEqual(MoveTagCategory.advantage),
  advantageWorse(MoveTagCategory.advantage),
  advantageClearlyLosing(MoveTagCategory.advantage),
  advantageUndetermined(MoveTagCategory.advantage),

  // ── clockSituation ──
  clockCritical(MoveTagCategory.clockSituation),
  clockLow(MoveTagCategory.clockSituation),
  clockComfortable(MoveTagCategory.clockSituation),
  clockUnknown(MoveTagCategory.clockSituation),

  // ── thinkTime ──
  thinkInstant(MoveTagCategory.thinkTime),
  thinkNormal(MoveTagCategory.thinkTime),
  thinkLong(MoveTagCategory.thinkTime),
  thinkUnknown(MoveTagCategory.thinkTime),

  // ══════════════════════════════════════════════════════════════════════
  // tacticalTheme: motifs enabled by the blunder, mapped from the Lichess
  // puzzle themes exposed by `chess_tagger`. Multiple values may co-occur
  // (e.g. an attraction followed by a fork); themes are additive
  // (`mateIn2` also carries `mate`, `underPromotion` also carries
  // `promotion`).
  //
  // The list mirrors the FULL `PuzzleTheme` enum so future adjustments are
  // just deletions. To remove a theme: (1) delete its value here, (2) delete
  // its row from `_themeToTag` in `puzzle_themes_classifier.dart`, (3) delete
  // its rows in `move_tags_labels.dart`.
  //
  // Values that the classifier never produces (see `MoveTagKind.isEmitted`)
  // are kept for completeness.
  // ══════════════════════════════════════════════════════════════════════

  // --- motifs ---
  tacticalAdvancedPawn(MoveTagCategory.tacticalTheme),
  tacticalAttackingF2F7(MoveTagCategory.tacticalTheme),
  tacticalCapturingDefender(MoveTagCategory.tacticalTheme),
  tacticalDiscoveredAttack(MoveTagCategory.tacticalTheme),
  tacticalDoubleCheck(MoveTagCategory.tacticalTheme),
  tacticalExposedKing(MoveTagCategory.tacticalTheme),
  tacticalFork(MoveTagCategory.tacticalTheme),
  tacticalHangingPiece(MoveTagCategory.tacticalTheme),
  tacticalKingsideAttack(MoveTagCategory.tacticalTheme),
  tacticalPin(MoveTagCategory.tacticalTheme),
  tacticalQueensideAttack(MoveTagCategory.tacticalTheme),
  tacticalSacrifice(MoveTagCategory.tacticalTheme),
  tacticalSkewer(MoveTagCategory.tacticalTheme),
  tacticalTrappedPiece(MoveTagCategory.tacticalTheme),

  // --- advanced ---
  tacticalAttraction(MoveTagCategory.tacticalTheme),
  tacticalClearance(MoveTagCategory.tacticalTheme),
  tacticalCollinearMove(MoveTagCategory.tacticalTheme),
  tacticalDefensiveMove(MoveTagCategory.tacticalTheme),
  tacticalDeflection(MoveTagCategory.tacticalTheme),
  tacticalInterference(MoveTagCategory.tacticalTheme),
  tacticalIntermezzo(MoveTagCategory.tacticalTheme),
  tacticalQuietMove(MoveTagCategory.tacticalTheme),
  tacticalXRayAttack(MoveTagCategory.tacticalTheme),

  // --- mates ---
  tacticalMate(MoveTagCategory.tacticalTheme),
  tacticalMateIn1(MoveTagCategory.tacticalTheme),
  tacticalMateIn2(MoveTagCategory.tacticalTheme),
  tacticalMateIn3(MoveTagCategory.tacticalTheme),
  tacticalMateIn4(MoveTagCategory.tacticalTheme),
  tacticalMateIn5(MoveTagCategory.tacticalTheme),

  // --- mateThemes ---
  tacticalAnastasiaMate(MoveTagCategory.tacticalTheme),
  tacticalArabianMate(MoveTagCategory.tacticalTheme),
  tacticalBackRankMate(MoveTagCategory.tacticalTheme),
  tacticalBodenMate(MoveTagCategory.tacticalTheme),
  tacticalDoubleBishopMate(MoveTagCategory.tacticalTheme),
  tacticalDovetailMate(MoveTagCategory.tacticalTheme),
  tacticalHookMate(MoveTagCategory.tacticalTheme),
  tacticalSmotheredMate(MoveTagCategory.tacticalTheme),

  // --- specialMoves ---
  tacticalCastling(MoveTagCategory.tacticalTheme),
  tacticalEnPassant(MoveTagCategory.tacticalTheme),
  tacticalPromotion(MoveTagCategory.tacticalTheme),
  tacticalUnderPromotion(MoveTagCategory.tacticalTheme),

  // --- not emitted by the current classifier (kept for completeness) ---
  // zugzwang: needs `zugzwangProbes`.
  tacticalZugzwang(MoveTagCategory.tacticalTheme),
  // goals: need `finalEvaluation`.
  tacticalAdvantage(MoveTagCategory.tacticalTheme),
  tacticalCrushing(MoveTagCategory.tacticalTheme),
  tacticalEquality(MoveTagCategory.tacticalTheme),
  // lengths: descriptors of the line, not a tactic.
  tacticalLong(MoveTagCategory.tacticalTheme),
  tacticalOneMove(MoveTagCategory.tacticalTheme),
  tacticalShort(MoveTagCategory.tacticalTheme),
  tacticalVeryLong(MoveTagCategory.tacticalTheme),

  // "No tactical theme detected (or could not analyze)". Emitted by the
  // classifier so every analyzed blunder carries at least one tag in this
  // category, exactly like `originUnclassified` does for `origin`.
  tacticalUnclassified(MoveTagCategory.tacticalTheme),

  // ══════════════════════════════════════════════════════════════════════
  // endgameType: which endgame type the blunder occurred in. Orthogonal
  // to the tactical motif — a rook-endgame blunder can also be a fork.
  // ══════════════════════════════════════════════════════════════════════
  endgameBishop(MoveTagCategory.endgameType),
  endgameKnight(MoveTagCategory.endgameType),
  endgamePawn(MoveTagCategory.endgameType),
  endgameQueen(MoveTagCategory.endgameType),
  endgameQueenRook(MoveTagCategory.endgameType),
  endgameRook(MoveTagCategory.endgameType),
  // ── endgameType ──
  // "Not an endgame, or could not determine the endgame type". Emitted by the
  // classifier so every analyzed blunder carries at least one tag here.
  endgameUnclassified(MoveTagCategory.endgameType);

  const MoveTag(this.category);

  final MoveTagCategory category;

  /// All tags of [category], e.g. to build a filter section.
  static List<MoveTag> of(MoveTagCategory category) =>
      values.where((t) => t.category == category).toList();

  /// Looks up a tag by its persisted [name]. Returns null for unknown names
  /// (e.g. a tag removed from the enum but still present in old rows).
  static MoveTag? fromName(String name) => _byName[name];

  static final Map<String, MoveTag> _byName = {
    for (final t in values) t.name: t,
  };
}

/// Tags the classifier never produces; they stay in the enum for
/// completeness. To emit one again, remove it here and give the tagger the
/// input it needs:
///  - goals (`advantage`, `crushing`, `equality`): need `finalEvaluation`.
///  - `zugzwang`: needs `zugzwangProbes`.
///  - line-length descriptors: describe the line, not the tactic.
///  - `quietMove`, `defensiveMove`: not significant for tactics.
const Set<MoveTag> _notEmitted = {
  MoveTag.tacticalZugzwang,
  MoveTag.tacticalAdvantage,
  MoveTag.tacticalCrushing,
  MoveTag.tacticalEquality,
  MoveTag.tacticalLong,
  MoveTag.tacticalOneMove,
  MoveTag.tacticalShort,
  MoveTag.tacticalVeryLong,
  MoveTag.tacticalQuietMove,
  MoveTag.tacticalDefensiveMove,
};

/// Values that stand for missing information ("unclassified", "unknown").
const Set<MoveTag> _placeholders = {
  MoveTag.originUnclassified,
  MoveTag.lossUndetermined,
  MoveTag.advantageUndetermined,
  MoveTag.clockUnknown,
  MoveTag.thinkUnknown,
  MoveTag.tacticalUnclassified,
  MoveTag.endgameUnclassified,
};

/// What kind of value a [MoveTag] is, for code that lists or suggests tags.
extension MoveTagKind on MoveTag {
  /// Whether the classifier can assign this tag.
  bool get isEmitted => !_notEmitted.contains(this);

  /// Whether this tag only says that the information is missing.
  bool get isPlaceholder => _placeholders.contains(this);
}

/// Helpers for a set of tags used as a filter selection.
extension MoveTagSelection on Set<MoveTag> {
  /// The tags grouped by category.
  Map<MoveTagCategory, Set<MoveTag>> get byCategory {
    final result = <MoveTagCategory, Set<MoveTag>>{};
    for (final tag in this) {
      (result[tag.category] ??= {}).add(tag);
    }
    return result;
  }

  /// Whether [moveTags] satisfy this selection: for every category with
  /// selected tags, at least one of them must be present. An empty
  /// selection matches everything.
  bool matches(Set<MoveTag> moveTags) =>
      byCategory.values.every((selected) => selected.any(moveTags.contains));

  /// The first tag of [category] in this set, or null when there is none.
  ///
  /// Convenient for single-occurrence categories. For multi-occurrence
  /// categories ([MoveTagCategory.tacticalTheme]) use [tagsOf] to avoid
  /// losing the extra values.
  MoveTag? tagOf(MoveTagCategory category) =>
      where((t) => t.category == category).firstOrNull;

  /// All tags of [category] in this set.
  Set<MoveTag> tagsOf(MoveTagCategory category) =>
      where((t) => t.category == category).toSet();
}

/// Whether the blunder trainer can train the tags of a category.
extension MoveTagCategoryKind on MoveTagCategory {
  bool get isTrainable =>
      this == MoveTagCategory.tacticalTheme ||
      this == MoveTagCategory.endgameType;
}
