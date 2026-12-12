import 'dart:math';

import '../entities/clock.dart';
import '../entities/move_tag.dart';
import 'move_context.dart';

const int _centisPerSecond = 100;

/// Moves a game is assumed to last (Lichess' total time = initial + 40 increments).
const int _estimatedMoves = 40;

int _totalCentis(Clock clock) =>
    (clock.initial + _estimatedMoves * clock.increment) * _centisPerSecond;

/// Classifies how much time the user had left when deciding the move in
/// [ctx], relative to the estimated total time of the game.
///
/// [MoveTag.clockUnknown] when the clock or the move's time is missing.
MoveTag classifyClockSituation(MoveContext ctx) {
  final clock = ctx.clock;
  final clockCentis = ctx.move.clockCentis;
  if (clock == null || clockCentis == null) return MoveTag.clockUnknown;

  // The stored clock already includes this move's increment.
  final remaining = clockCentis - clock.increment * _centisPerSecond;
  final total = _totalCentis(clock);
  final config = ctx.config;

  final criticalLimit = max(
    config.clockCriticalMinCentis,
    (total * config.clockCriticalFraction).round(),
  );
  if (remaining < criticalLimit) return MoveTag.clockCritical;
  if (remaining < total * config.clockLowFraction) return MoveTag.clockLow;
  return MoveTag.clockComfortable;
}

/// Classifies the time the user spent on the move in [ctx] against a
/// per-move budget (estimated total time / 40).
///
/// [MoveTag.thinkUnknown] when the clock or any needed time is missing.
MoveTag classifyThinkTime(MoveContext ctx) {
  final clock = ctx.clock;
  final clockCentis = ctx.move.clockCentis;
  if (clock == null || clockCentis == null) return MoveTag.thinkUnknown;

  // Clock after the user's previous move; the initial time on the first one.
  final previous = ctx.previousOwn;
  final previousCentis = previous == null
      ? clock.initial * _centisPerSecond
      : previous.clockCentis;
  if (previousCentis == null) return MoveTag.thinkUnknown;

  final spent =
      previousCentis + clock.increment * _centisPerSecond - clockCentis;
  final budget = _totalCentis(clock) / _estimatedMoves;
  final config = ctx.config;

  if (spent < budget * config.thinkInstantFraction) return MoveTag.thinkInstant;
  if (spent > budget * config.thinkLongFraction) return MoveTag.thinkLong;
  return MoveTag.thinkNormal;
}
