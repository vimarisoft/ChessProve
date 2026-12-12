// core/utils/eco_utils.dart

/// Pure utility functions for ECO (Encyclopaedia of Chess Openings)
/// classification.
///
/// No Flutter, no Drift, no domain imports — this file is intentionally
/// dependency-free so it can be unit-tested in isolation and used anywhere
/// in the stack (domain, data, presentation).
///
/// ## ECO structure recap
///
/// The ECO system uses codes of the form [A-E][0-9][0-9]:
///   - Volume A  : Flank and irregular openings + 1.d4 Nf6 flank systems
///   - Volume B  : Semi-open games (1.e4, Black does NOT play 1...e5)
///   - Volume C  : French (C00-C19) + Open games (C20-C99) (1.e4 e5)
///   - Volume D  : Closed and semi-closed (Queen's Gambit, Grünfeld…)
///   - Volume E  : Indian defenses (1.d4 Nf6 2.c4)
///
/// ## Groups
///
/// A "group" is a semantically coherent sub-range within a volume, e.g.
/// "B20" represents the entire Sicilian Defence family (B20-B99).
/// Groups are stored as the ECO code of the lowest entry in the range.
///
/// ## Super-groups
///
/// Super-groups aggregate related families into 6 pedagogically useful
/// categories that cut across volume boundaries:
///
/// | Key           | Name                          | Ranges              |
/// |---------------|-------------------------------|---------------------|
/// | flank         | Flank openings                | A00-A09             |
/// | english       | English opening               | A10-A39             |
/// | indian_flank  | Indian flank systems          | A40-A99             |
/// | semi_open     | Semi-open games               | B00-B99 + C00-C19   |
/// | open          | Open games                    | C20-C99             |
/// | closed        | Closed and Indian systems     | D00-D99 + E00-E99   |
///
/// Note: The French Defence (C00-C19) is classified as semi-open because it
/// is a response to 1.e4 — pedagogically it belongs with Caro-Kann, Sicilian,
/// etc., not with 1.e4 e5 open games.
library;

import 'package:chess_prove/l10n/app_localizations.dart';

// ── Internal range tables ─────────────────────────────────────────────────────

/// Maps the start of each ECO group range to its human-readable name.
///
/// Format: ECO numeric prefix (letter stripped) is compared against sorted
/// ranges at runtime.  Keys are (letter, startNum) tuples encoded as
/// "$letter$startNum" for lookup convenience.
///
/// Source: standard ECO encyclopaedia groupings.
Map<String, String> _groupNames(AppLocalizations l10n) => {
  // ── Volume A ──────────────────────────────────────────────────────────────
  'A00': l10n.ecoNameA00,
  'A04': l10n.ecoNameA04,
  'A10': l10n.ecoNameA10,
  'A40': l10n.ecoNameA40,
  'A51': l10n.ecoNameA51,
  'A53': l10n.ecoNameA53,
  'A80': l10n.ecoNameA80,
  // ── Volume B ──────────────────────────────────────────────────────────────
  'B00': l10n.ecoNameB00,
  'B01': l10n.ecoNameB01,
  'B02': l10n.ecoNameB02,
  'B06': l10n.ecoNameB06,
  'B10': l10n.ecoNameB10,
  'B20': l10n.ecoNameB20,
  // ── Volume C ──────────────────────────────────────────────────────────────
  'C00': l10n.ecoNameC00,
  'C20': l10n.ecoNameC20,
  'C40': l10n.ecoNameC40,
  'C50': l10n.ecoNameC50,
  'C60': l10n.ecoNameC60,
  // ── Volume D ──────────────────────────────────────────────────────────────
  'D00': l10n.ecoNameD00,
  'D10': l10n.ecoNameD10,
  'D20': l10n.ecoNameD20,
  'D30': l10n.ecoNameD30,
  'D70': l10n.ecoNameD70,
  'D80': l10n.ecoNameD80,
  // ── Volume E ──────────────────────────────────────────────────────────────
  'E00': l10n.ecoNameE00,
  'E10': l10n.ecoNameE10,
  'E12': l10n.ecoNameE12,
  'E20': l10n.ecoNameE20,
  'E60': l10n.ecoNameE60,
};

/// Super-group key → display name.
Map<String, String> _superGroupNames(AppLocalizations l10n) => {
  'flank': l10n.ecoSuperGroupFlank,
  'english': l10n.ecoSuperGroupEnglish,
  'indian_flank': l10n.ecoSuperGroupIndianFlank,
  'semi_open': l10n.ecoSuperGroupSemiOpen,
  'open': l10n.ecoSuperGroupOpen,
  'closed': l10n.ecoSuperGroupClosed,
};

// ── Public API ────────────────────────────────────────────────────────────────

/// Returns the ECO group code for [eco], i.e. the first code of the
/// semantically coherent range that contains [eco].
///
/// Examples:
/// ```dart
/// ecoGroup('B45')  // → 'B20'   (Sicilian)
/// ecoGroup('C65')  // → 'C60'   (Ruy López)
/// ecoGroup('D35')  // → 'D30'   (QGD)
/// ecoGroup('A15')  // → 'A10'   (English)
/// ecoGroup('XYZ')  // → null    (invalid)
/// ```
String? ecoGroup(String? eco, AppLocalizations l10n) {
  if (eco == null || eco.length < 3) return null;
  final letter = eco[0].toUpperCase();
  final num = int.tryParse(eco.substring(1));
  if (num == null) return null;

  // Collect all group start numbers for this letter, sorted descending.
  final candidates =
      _groupNames(l10n).keys
          .where((k) => k.startsWith(letter))
          .map((k) => int.parse(k.substring(1)))
          .toList()
        ..sort((a, b) => b.compareTo(a)); // descending

  // Find the largest start number that is ≤ num.
  for (final start in candidates) {
    if (num >= start) return '$letter${start.toString().padLeft(2, '0')}';
  }
  return null;
}

/// Returns the human-readable name of the ECO group containing [eco].
///
/// Examples:
/// ```dart
/// ecoGroupName('B45')  // → 'Sicilian Defence'
/// ecoGroupName('C65')  // → 'Ruy López (Spanish Opening)'
/// ```
String? ecoGroupName(String? eco, AppLocalizations l10n) {
  final group = ecoGroup(eco, l10n);
  if (group == null) return null;
  return _groupNames(l10n)[group];
}

/// Returns the super-group key for [eco].
///
/// Super-group keys: 'flank' | 'english' | 'indian_flank' |
///                   'semi_open' | 'open' | 'closed'
///
/// Examples:
/// ```dart
/// ecoSuperGroup('B45')  // → 'semi_open'
/// ecoSuperGroup('C65')  // → 'open'
/// ecoSuperGroup('D35')  // → 'closed'
/// ecoSuperGroup('A25')  // → 'english'
/// ```
String? ecoSuperGroup(String? eco) {
  if (eco == null || eco.length < 3) return null;
  final letter = eco[0].toUpperCase();
  final num = int.tryParse(eco.substring(1));
  if (num == null) return null;

  return switch (letter) {
    'A' => switch (num) {
      < 10 => 'flank',
      < 40 => 'english',
      _ => 'indian_flank',
    },
    'B' => 'semi_open',
    'C' => num < 20 ? 'semi_open' : 'open', // French = semi_open
    'D' || 'E' => 'closed',
    _ => null,
  };
}

/// Returns the display name of the super-group for [eco].
///
/// Examples:
/// ```dart
/// ecoSuperGroupName('B45')  // → 'Semi open openings'
/// ecoSuperGroupName('E60')  // → 'Closed and indian openings'
/// ```
String? ecoSuperGroupName(String? eco, AppLocalizations l10n) {
  final key = ecoSuperGroup(eco);
  if (key == null) return null;
  return _superGroupNames(l10n)[key];
}

/// Validates that [eco] is a well-formed ECO code ([A-E][0-9][0-9]).
///
/// Does NOT check whether the code actually exists in the ECO encyclopaedia —
/// only that the format is correct.
bool isValidEco(String? eco) {
  if (eco == null || eco.length != 3) return false;
  final letter = eco[0].toUpperCase();
  if (!{'A', 'B', 'C', 'D', 'E'}.contains(letter)) return false;
  return int.tryParse(eco.substring(1)) != null;
}
