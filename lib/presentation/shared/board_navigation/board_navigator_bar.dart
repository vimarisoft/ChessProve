import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:chess_prove/l10n/app_localizations.dart';
import 'package:chess_prove/presentation/shared/extensions/display_extensions.dart';

import 'explorable_game_navigation_state.dart';
import 'game_navigation_state.dart';

/// Minimum width, in logical pixels, needed to comfortably fit the
/// transport buttons and the chip strip on a single row. Used to
/// auto-select [BoardNavigatorLayout.oneLine] when
/// layout is [BoardNavigatorLayout.auto].
const double _kOneLineMinWidth = 380.0;

/// How [BoardNavigatorBar] arranges the chip strip and transport buttons.
///
///  - [twoLine]: chip strip on its own row, full transport row (first, prev,
///    target, next, last) below it. Suited to wider layouts (tablets).
///  - [oneLine]: everything in a single row — first/prev on the left,
///    next/last on the right, chip strip in between. The "return to target"
///    button is folded into that same row, appearing on whichever side the
///    target position currently is (or hidden if already there). Suited to
///    narrow layouts (phones) where vertical space is scarce.
///  - [auto] to let the widget pick automatically based
///     on its own available width. See [BoardNavigatorBar.layout]
///

enum BoardNavigatorLayout { twoLine, oneLine, auto }

/// Unified move navigation control shared by every board screen.
///
/// Combines two things that used to live in separate, feature-specific
/// widgets:
///  - A horizontal, scrollable strip of move chips (one per ply) that the
///    user can tap to jump directly to that position, similar to a PGN
///    move list.
///  - A row of transport controls (first / previous / target / next / last)
///    for stepping through the position sequence one move at a time.
///
/// This widget is purely presentational: it renders [state] and reports the
/// user's intent through [onGoTo], including for the "return to target" (⊙)
/// button, which simply calls `onGoTo(state.focusIndex - 1)`. It never
/// mutates state itself. The calling screen's notifier is expected to
/// implement `BoardWithNavigatorController.goTo` and wire it into this
/// callback.
///
/// While visible, the widget grabs keyboard focus so the arrow keys step
/// through moves the same way the transport buttons do (Ctrl+arrow jumps to
/// the first/last reachable position). No focus ring is shown; this is
/// purely a keyboard convenience layered on top of the existing taps.
///
/// Exploration support (the branch-divergence styling on chips, and what
/// happens when the user taps "return to target") is deliberately not part
/// of [GameNavigationState] itself, since it only matters to this widget.
/// Instead it is selected at construction time via one of two constructors:
///
///  - The default constructor is for screens whose state does not support
///    free exploration. Exploration-only visuals are simply never shown.
///  - [BoardNavigatorBar.explorable] is for screens whose state extends
///    [ExplorableGameNavigationState]. The compiler enforces that only such
///    states can supply exploration info, so it's impossible to pass
///    exploration flags for a state that doesn't support it.
class BoardNavigatorBar extends StatefulWidget {
  /// The navigation state to render. [GameNavigationState.navigatorMoves] is
  /// the move list shown in the chip strip; [GameNavigationState.browseIndex]
  /// is the currently highlighted chip; [GameNavigationState.navigatorLockedUpperBound]
  /// caps how far the user can navigate (e.g. to hide the continuation of a
  /// game until a puzzle has been attempted).
  final GameNavigationState state;

  /// Called when the user taps a chip, presses an arrow key, or taps a
  /// step/first/last transport button. [index] is a position within
  /// [state.navigatorMoves], using the same -1-based convention as
  /// [GameNavigationState.browseIndex] (-1 means "before the first move").
  final void Function(int index) onGoTo;

  /// Tooltip shown on the "return to target" button. Screens name their
  /// target differently (e.g. "Return to the position" vs "Go to the problem"),
  /// so this is left to the caller rather than hardcoded.
  final String? targetTooltip;

  /// Which visual arrangement to use. Defaults to [BoardNavigatorLayout.twoLine]
  ///
  /// Pass [BoardNavigatorLayout.auto] to auto-select based on the width actually available to this
  /// widget (measured via an internal [LayoutBuilder]): [BoardNavigatorLayout.oneLine]
  /// when there's room for buttons + chip strip on one row, [BoardNavigatorLayout.twoLine]
  /// otherwise. Safe to opt into from any context — inside a scrollable panel
  /// a "wrong" guess only costs a bit of extra scroll height, never an overflow.
  final BoardNavigatorLayout layout;

  /// Whether the chip strip should render branch-divergence styling.
  ///
  /// Always `false` on the non-explorable constructor. On
  /// [BoardNavigatorBar.explorable] it mirrors the supplied state's own
  /// `isExploring`.
  final bool isExploring;

  /// The index (within the game line) at which the active exploration
  /// branch diverged, or `null` when not exploring.
  ///
  /// Used together with [isExploring] to tell chips that belong to the
  /// original game line apart from chips the user played freely. Always
  /// `null` on the non-explorable constructor.
  final int? branchDivergenceIndex;

  final bool showAnnotations;

  /// For screens whose state does not support free exploration.
  const BoardNavigatorBar({
    required this.state,
    required this.onGoTo,
    this.targetTooltip,
    this.layout = BoardNavigatorLayout.twoLine,
    this.showAnnotations = true,
    super.key,
  }) : isExploring = false,
       branchDivergenceIndex = null;

  /// For screens whose state extends [ExplorableGameNavigationState].
  ///
  /// [isExploring] and [branchDivergenceIndex] are derived directly from
  /// [state], so the caller never needs to read or forward them manually.
  BoardNavigatorBar.explorable({
    required ExplorableGameNavigationState state,
    required this.onGoTo,
    this.targetTooltip,
    this.layout = BoardNavigatorLayout.twoLine,
    this.showAnnotations = true,
    super.key,
  }) : state = state,
       isExploring = state.isExploring,
       branchDivergenceIndex = state.branchDivergenceIndex;

  @override
  State<BoardNavigatorBar> createState() => _BoardNavigatorBarState();
}

/// Which side of the chip strip the "return to target" button appears on,
/// in [BoardNavigatorLayout.oneLine]. `none` hides it entirely.
enum _TargetSide { left, right, none }

class _BoardNavigatorBarState extends State<BoardNavigatorBar> {
  late final ScrollController _scrollController;

  // Grabs keyboard focus on mount so arrow keys work without the user
  // needing to tap anything first. No visual focus ring is shown.
  late final FocusNode _focusNode;

  // One GlobalKey per rendered chip. All visible chips are always mounted
  // (SingleChildScrollView, not ListView.builder), so a chip's context is
  // guaranteed available for Scrollable.ensureVisible whenever it is on
  // screen, without needing offset estimation.
  final Map<int, GlobalKey> _keys = {};

  GlobalKey _keyFor(int i) => _keys.putIfAbsent(i, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _focusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToActive();
      _focusNode.requestFocus();
    });
  }

  @override
  void didUpdateWidget(BoardNavigatorBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.browseIndex != widget.state.browseIndex ||
        oldWidget.state.navigatorLockedUpperBound !=
            widget.state.navigatorLockedUpperBound) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToActive() {
    if (!_scrollController.hasClients) return;
    final i = widget.state.browseIndex;
    if (i < 0) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
      return;
    }
    final ctx = _keys[i]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.5,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  // Mirrors the transport buttons: plain arrows step one ply, Ctrl+arrow
  // jumps to the start/end. KeyRepeatEvent is handled too so holding the
  // key down keeps stepping, same as auto-repeat on IconButton.
  KeyEventResult _handleKeyEvent(
    KeyEvent event, {
    required bool atStart,
    required bool canForward,
    required int lastReachableIndex,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final isCtrl = HardwareKeyboard.instance.isControlPressed;
    final browseIndex = widget.state.browseIndex;

    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      if (isCtrl) {
        widget.onGoTo(lastReachableIndex);
      } else if (canForward) {
        widget.onGoTo(browseIndex + 1);
      }
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      if (isCtrl) {
        widget.onGoTo(-1);
      } else if (!atStart) {
        widget.onGoTo(browseIndex - 1);
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    final moves = state.navigatorMoves;
    final problemPos = state.focusIndex - 1;

    // Number of chips actually rendered, and the furthest index reachable
    // via the transport buttons. Both collapse to the full move list when
    // the state imposes no upper bound.
    final lastReachableIndex =
        state.navigatorLockedUpperBound ?? moves.length - 1;
    final visibleCount = (lastReachableIndex + 1).clamp(0, moves.length);

    final atStart = state.browseIndex <= -1;
    final canForward = state.browseIndex < lastReachableIndex;
    final atLastPage = state.browseIndex == lastReachableIndex;

    // The "return to target" button is disabled/hidden only when the board
    // is already showing the focus position and there's no active
    // exploration branch to discard — this avoids a confusing no-op tap.
    final atTargetAndNotExploring =
        state.atFocusPosition && !widget.isExploring;

    final targetSide = atTargetAndNotExploring
        ? _TargetSide.none
        : state.browseIndex <= problemPos
        ? _TargetSide.right
        : _TargetSide.left;

    final focus = Focus(
      focusNode: _focusNode,
      onKeyEvent: (node, event) => _handleKeyEvent(
        event,
        atStart: atStart,
        canForward: canForward,
        lastReachableIndex: lastReachableIndex,
      ),
      child: _buildForLayout(
        widget.layout,
        context,
        moves,
        visibleCount,
        problemPos,
        atStart,
        canForward,
        atLastPage,
        atTargetAndNotExploring,
        targetSide,
        lastReachableIndex,
        widget.showAnnotations,
        l10n,
      ),

      // Auto: measure own available width and decide.
    );
    return focus;
  }

  /// Dispatches to [_buildTwoLine] or [_buildOneLine] for a resolved (non-null)
  /// [layout] — shared by the explicit and auto-detected paths above.
  Widget _buildForLayout(
    BoardNavigatorLayout layout,
    BuildContext context,
    List<dynamic> moves,
    int visibleCount,
    int problemPos,
    bool atStart,
    bool canForward,
    bool atLastPage,
    bool atTargetAndNotExploring,
    _TargetSide targetSide,
    int lastReachableIndex,
    bool showAnnotations,
    AppLocalizations l10n,
  ) {
    return switch (layout) {
      BoardNavigatorLayout.twoLine => _buildTwoLine(
        context,
        moves,
        visibleCount,
        problemPos,
        atStart,
        canForward,
        atLastPage,
        atTargetAndNotExploring,
        lastReachableIndex,
        showAnnotations,
        l10n,
      ),
      BoardNavigatorLayout.oneLine => _buildOneLine(
        context,
        moves,
        visibleCount,
        problemPos,
        atStart,
        canForward,
        atLastPage,
        atTargetAndNotExploring,
        targetSide,
        lastReachableIndex,
        showAnnotations,
        l10n,
      ),
      BoardNavigatorLayout.auto => LayoutBuilder(
        builder: (context, constraints) => _buildForLayout(
          constraints.maxWidth >= _kOneLineMinWidth
              ? BoardNavigatorLayout.oneLine
              : BoardNavigatorLayout.twoLine,
          context,
          moves,
          visibleCount,
          problemPos,
          atStart,
          canForward,
          atLastPage,
          atTargetAndNotExploring,
          targetSide,
          lastReachableIndex,
          showAnnotations,
          l10n,
        ),
      ),
    };
  }

  Widget _buildTwoLine(
    BuildContext context,
    List<dynamic> moves,
    int visibleCount,
    int problemPos,
    bool atStart,
    bool canForward,
    bool atLastPage,
    bool atTargetAndNotExploring,
    int lastReachableIndex,
    bool showAnnotations,
    AppLocalizations l10n,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: _buildChipStrip(
            context,
            moves,
            visibleCount,
            problemPos,
            showAnnotations,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _firstButton(atStart),
            _prevButton(atStart),
            _targetButton(context, atTargetAndNotExploring, l10n),
            _nextButton(canForward),
            _lastButton(atLastPage, lastReachableIndex),
          ],
        ),
      ],
    );
  }

  // Everything on one row: first/prev on the left, next/last on the right,
  // chip strip filling the middle via Expanded. The target button is folded
  // into whichever side the target currently sits on, so the chip strip
  // shifts slightly as it appears/disappears — an accepted tradeoff to
  // avoid reserving permanent space for a button that's often hidden.
  Widget _buildOneLine(
    BuildContext context,
    List<dynamic> moves,
    int visibleCount,
    int problemPos,
    bool atStart,
    bool canForward,
    bool atLastPage,
    bool atTargetAndNotExploring,
    _TargetSide targetSide,
    int lastReachableIndex,
    bool showAnnotations,
    AppLocalizations l10n,
  ) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          _firstButton(atStart),
          _prevButton(atStart),
          if (targetSide == _TargetSide.left)
            _targetButton(context, atTargetAndNotExploring, l10n),
          Expanded(
            child: _buildChipStrip(
              context,
              moves,
              visibleCount,
              problemPos,
              showAnnotations,
            ),
          ),
          if (targetSide == _TargetSide.right)
            _targetButton(context, atTargetAndNotExploring, l10n),
          _nextButton(canForward),
          _lastButton(atLastPage, lastReachableIndex),
        ],
      ),
    );
  }

  Widget _buildChipStrip(
    BuildContext context,
    List<dynamic> moves,
    int visibleCount,
    int problemPos,
    bool showAnnotations,
  ) {
    final state = widget.state;
    // Chips at or before the branch divergence point belong to the original
    // game line; chips after it were played freely by the user during
    // exploration. Only meaningful while isExploring is true.
    final divergence = widget.branchDivergenceIndex;

    return SizedBox(
      height: 36,
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(visibleCount, (i) {
            final isActive = i == state.browseIndex;
            final isFocus = i == problemPos;
            final isBranchMove =
                widget.isExploring && divergence != null && i > divergence;
            return _MoveChip(
              key: _keyFor(i),
              label: showAnnotations
                  ? state.navigatorMoves[i].moveLabel
                  : state.navigatorMoves[i].moveLabelNoAnnotations,
              //label: state.navigatorMoves[i].moveLabel ,

              isActive: isActive,
              isFocus: isFocus,
              isBranchMove: isBranchMove,
              onTap: () => widget.onGoTo(i),
            );
          }),
        ),
      ),
    );
  }

  Widget _firstButton(bool atStart) => IconButton(
    icon: const Icon(Icons.first_page),
    onPressed: atStart ? null : () => widget.onGoTo(-1),
    visualDensity: VisualDensity.standard,
  );

  Widget _prevButton(bool atStart) => IconButton(
    icon: const Icon(Icons.chevron_left),
    onPressed: atStart
        ? null
        : () => widget.onGoTo(widget.state.browseIndex - 1),
    visualDensity: VisualDensity.standard,
  );

  Widget _nextButton(bool canForward) => IconButton(
    icon: const Icon(Icons.chevron_right),
    onPressed: canForward
        ? () => widget.onGoTo(widget.state.browseIndex + 1)
        : null,
    visualDensity: VisualDensity.standard,
  );

  Widget _lastButton(bool atLastPage, int lastReachableIndex) => IconButton(
    icon: const Icon(Icons.last_page),
    onPressed: atLastPage ? null : () => widget.onGoTo(lastReachableIndex),
    visualDensity: VisualDensity.standard,
  );

  Widget _targetButton(
    BuildContext context,
    bool atTargetAndNotExploring,
    AppLocalizations l10n,
  ) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      icon: const Icon(Icons.my_location),
      tooltip: widget.targetTooltip ?? l10n.backToPosition,
      onPressed: atTargetAndNotExploring
          ? null
          : () => widget.onGoTo(widget.state.focusIndex - 1),
      color: atTargetAndNotExploring
          ? colors.onSurface.withValues(alpha: 0.38)
          : colors.primary,
    );
  }
}

/// A single tappable move chip in the [BoardNavigatorBar] strip.
///
/// Visual states, in increasing priority:
///  - Plain: an ordinary move from the game line.
///  - Branch: a move the user played freely during exploration — tinted
///    with the tertiary color scheme and marked with a small split icon so
///    it reads as distinct from the original game line.
///  - Focus: the move under review for this board session (e.g. the
///    blunder), outlined in red.
///  - Active: the move currently displayed on the board — filled with the
///    primary color, which takes precedence over the other two visual cues.
class _MoveChip extends StatelessWidget {
  final String label;
  final bool isActive;
  final bool isFocus;
  final bool isBranchMove;
  final VoidCallback onTap;

  const _MoveChip({
    required this.label,
    required this.isActive,
    required this.isFocus,
    required this.isBranchMove,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final Color background = isActive
        ? colors.primary
        : isBranchMove
        ? colors.tertiaryContainer
        : isFocus
        ? Colors.red.withValues(alpha: 0.15)
        : colors.surface;

    final Color borderColor = isFocus && !isActive
        ? Colors.red.withValues(alpha: 0.6)
        : isActive
        ? colors.primary
        : isBranchMove
        ? colors.tertiary
        : colors.outlineVariant;

    final Color textColor = isActive
        ? colors.onPrimary
        : isBranchMove
        ? colors.onTertiaryContainer
        : colors.onSurface;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: borderColor,
            width: isFocus && !isActive ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isBranchMove) ...[
              Icon(Icons.call_split, size: 11, color: textColor),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontFamily: 'monospace',
                color: textColor,
                fontWeight: isFocus ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
