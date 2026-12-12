// presentation/shared/board/eval_bar.dart

import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chess_prove/domain/entities/engine_variant.dart';
import 'package:chess_prove/presentation/shared/engine/engine_enabled_provider.dart';
import 'package:chess_prove/presentation/shared/engine/engine_notifier.dart';
import 'package:chess_prove/presentation/shared/engine/engine_state.dart';

const double kMinFilledBar = 0.02;

/// Scale of the bar, centipawns value which makes the bar 75 % filled
const int kCp75FilledBar = 300;

/// Vertical bar showing the current engine evaluation as a filled
/// proportion (lichess-style): more black fill means black is better.
///
/// Renders nothing — [SizedBox.shrink] — whenever the engine is off or
/// hasn't produced a usable evaluation for [fen] yet. This mirrors the exact
/// condition already used for the board's own engine arrows, so the arrows
/// and this bar always appear and disappear together.
class EvalBar extends ConsumerWidget {
  final String fen;

  /// Board orientation, so the bar always shows "your" side at the bottom
  /// regardless of which color the board is flipped to.
  final Side orientation;

  /// The centipawns evaluation of the position, to be able to render the
  ///   bar when stockfish is disabled
  final int? eval;

  const EvalBar({
    super.key,
    required this.fen,
    required this.orientation,
    this.eval,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isEnabled = ref.watch(engineEnabledProvider);
    final engineState = isEnabled
        ? ref.watch(engineProvider(fen))
        : const EngineState();
    final isEngineUsable =
        isEnabled &&
        {
          EngineStatus.analyzing,
          EngineStatus.ready,
        }.contains(engineState.status) &&
        engineState.variants.isNotEmpty;

    //No engine and no external eval, void bar
    if (!isEngineUsable && eval == null) return const SizedBox.shrink();

    final whiteFraction = isEngineUsable
        ? _whiteFractionOf(engineState.variants.first)
        : _whiteFractionFromCp(eval!);
    final whitePortion = Container(color: Colors.white);
    final blackPortion = Container(color: Colors.black87);

    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: Column(
        children: orientation == Side.white
            ? [
                Expanded(flex: _flex(1 - whiteFraction), child: blackPortion),
                Expanded(flex: _flex(whiteFraction), child: whitePortion),
              ]
            : [
                Expanded(flex: _flex(whiteFraction), child: whitePortion),
                Expanded(flex: _flex(1 - whiteFraction), child: blackPortion),
              ],
      ),
    );
  }

  int _flex(double fraction) => (fraction * 1000).round().clamp(1, 999);

  /// Converts the best line's score into the fraction of the bar filled by
  /// white, from ~0 (black winning big) to ~1 (white winning big).
  double _whiteFractionOf(EngineVariant variant) {
    if (variant.mateIn != null) {
      return variant.mateIn! > 0 ? 1 - kMinFilledBar : kMinFilledBar;
    }
    return _whiteFractionFromCp(variant.whiteCentipawns);
  }

  double _whiteFractionFromCp(int cp) {
    final fraction = 0.5 + 0.5 * (cp / (cp.abs() + kCp75FilledBar));
    return fraction.clamp(kMinFilledBar, 1 - kMinFilledBar);
  }
}
