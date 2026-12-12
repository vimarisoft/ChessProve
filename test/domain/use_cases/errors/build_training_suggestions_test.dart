// test/domain/use_cases/errors/build_training_suggestions_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/domain/entities/error_scope.dart';
import 'package:chess_prove/domain/entities/home_action.dart';
import 'package:chess_prove/domain/entities/home_message.dart';
import 'package:chess_prove/domain/entities/home_target.dart';
import 'package:chess_prove/domain/entities/move_tag.dart';
import 'package:chess_prove/domain/use_cases/errors/build_training_suggestions.dart';
import 'package:chess_prove/domain/use_cases/errors/compare_tag_stats.dart';

import '../../../support/error_stats_support.dart';

const _fork = MoveTag.tacticalFork;
const _hanging = MoveTag.tacticalHangingPiece;
const _pin = MoveTag.tacticalPin;
const _castling = MoveTag.tacticalCastling;
const _rook = MoveTag.endgameRook;
const _pawn = MoveTag.endgamePawn;
const _clockLow = MoveTag.clockLow;
const _clockCritical = MoveTag.clockCritical;
const _lossNone = MoveTag.lossNone;

const _frequent = SuggestionReason.frequent;
const _worsening = SuggestionReason.worsening;

void main() {
  late FakeErrorStatsRepository repo;
  late BuildTrainingSuggestions useCase;

  setUp(() {
    repo = FakeErrorStatsRepository();
    useCase = BuildTrainingSuggestions(
      compareTagStats: CompareTagStats(errorStats: repo, config: testConfig),
      config: testConfig,
    );
  });

  /// Programs a scope with 100 errors in each window.
  void program(
    ErrorScope scope, {
    Map<MoveTag, int> now = const {},
    Map<MoveTag, int> before = const {},
  }) => repo.program(
    scope,
    current: stats(100, now),
    previous: stats(100, before),
  );

  List<T> messages<T extends HomeMessage>(List<HomeAction> actions) =>
      actions.map((a) => a.message).whereType<T>().toList();

  group('trainer cards', () {
    test('suggest the most frequent tag of each category', () async {
      final counts = {_fork: 10, _hanging: 8, _rook: 7, _pawn: 6};
      program(ErrorScope.all, now: counts, before: counts);

      final cards = messages<TagSuggestionMessage>(await useCase());

      expect(cards.map((c) => c.trend.tag), [_fork, _rook]);
      expect(cards.map((c) => c.reasons), [
        {_frequent},
        {_frequent},
      ]);
    });

    test('ignore a most frequent tag that is too rare', () async {
      program(ErrorScope.all, now: {_hanging: 4}, before: {_hanging: 4});

      expect(messages<TagSuggestionMessage>(await useCase()), isEmpty);
    });

    test('never suggest castling', () async {
      final counts = {_castling: 20, _fork: 10};
      program(ErrorScope.all, now: counts, before: counts);

      final cards = messages<TagSuggestionMessage>(await useCase());

      expect(cards.map((c) => c.trend.tag), [_fork]);
    });

    test('merge frequent and worsening into one card', () async {
      program(ErrorScope.all, now: {_fork: 20}, before: {_fork: 3});

      final cards = messages<TagSuggestionMessage>(await useCase());

      expect(cards, hasLength(1));
      expect(cards.single.reasons, {_frequent, _worsening});
    });

    test('put worsening before frequent', () async {
      program(
        ErrorScope.all,
        now: {_hanging: 20, _fork: 15},
        before: {_hanging: 20, _fork: 3},
      );

      final cards = messages<TagSuggestionMessage>(await useCase());

      expect(cards.map((c) => c.trend.tag), [_fork, _hanging]);
      expect(cards.map((c) => c.reasons), [
        {_worsening},
        {_frequent},
      ]);
    });

    test('rank worsening missed opportunities above frequent errors', () async {
      program(ErrorScope.all, now: {_hanging: 20}, before: {_hanging: 20});
      program(
        ErrorScope.missedOpportunities,
        now: {_fork: 20},
        before: {_fork: 3},
      );

      final cards = messages<TagSuggestionMessage>(await useCase());

      expect(cards.map((c) => (c.scope, c.trend.tag)), [
        (ErrorScope.missedOpportunities, _fork),
        (ErrorScope.all, _hanging),
      ]);
    });

    test('give one card per scope, each training its own errors', () async {
      program(ErrorScope.all, now: {_fork: 10}, before: {_fork: 10});
      repo.program(
        ErrorScope.missedOpportunities,
        current: stats(40, {_fork: 10}),
        previous: stats(60, {_fork: 15}),
      );

      final actions = await useCase();
      final cards = actions
          .where((a) => a.message is TagSuggestionMessage)
          .toList();
      final criteria = [
        for (final a in cards)
          (a.target as TrainBlundersTarget).criteria.common,
      ];

      expect(cards.map((a) => (a.message as TagSuggestionMessage).scope), [
        ErrorScope.all,
        ErrorScope.missedOpportunities,
      ]);
      expect(criteria[0].tags, {_fork});
      expect(criteria[1].tags, {MoveTag.originOpponentErrorMissed, _fork});
      // The trainer covers the whole history: the window only diagnoses.
      expect(criteria.every((c) => c.window == null), isTrue);
    });
  });

  group('samples', () {
    test('a small current window gives nothing', () async {
      repo.program(
        ErrorScope.all,
        current: stats(20, {_fork: 15}),
        previous: stats(100, {_fork: 1}),
      );

      expect(await useCase(), isEmpty);
    });

    test(
      'without a previous baseline there is frequency but no trend',
      () async {
        repo.program(
          ErrorScope.all,
          current: stats(100, {_fork: 20}),
          previous: stats(10),
        );

        final actions = await useCase();

        expect(messages<TagSuggestionMessage>(actions).map((c) => c.reasons), [
          {_frequent},
        ]);
        expect(messages<ImprovementMessage>(actions), isEmpty);
        expect(messages<HabitMessage>(actions), isEmpty);
      },
    );
  });

  group('habits', () {
    test('only listed habits are reported, with no destination', () async {
      program(
        ErrorScope.all,
        now: {_clockLow: 30, _lossNone: 80},
        before: {_clockLow: 10, _lossNone: 50},
      );

      final actions = await useCase();
      final habits = actions.where((a) => a.message is HabitMessage).toList();

      expect(habits.map((a) => (a.message as HabitMessage).trend.tag), [
        _clockLow,
      ]);
      expect(habits.single.target, isNull);
    });
  });

  group('improvements', () {
    test('one for trainer tags and one for habits', () async {
      program(
        ErrorScope.all,
        now: {_fork: 6, _clockCritical: 10},
        before: {_fork: 20, _clockCritical: 30},
      );

      final actions = await useCase();
      final improvements = messages<ImprovementMessage>(actions);

      expect(improvements.map((m) => m.trend.tag), [_fork, _clockCritical]);
      expect(actions.last.target, isNull);
    });

    test('pick the biggest drop across scopes', () async {
      program(ErrorScope.all, now: {_fork: 6}, before: {_fork: 20});
      program(
        ErrorScope.missedOpportunities,
        now: {_pin: 2},
        before: {_pin: 25},
      );

      final improvements = messages<ImprovementMessage>(await useCase());

      expect(improvements.map((m) => (m.scope, m.trend.tag)), [
        (ErrorScope.missedOpportunities, _pin),
      ]);
    });

    test('never praise castling', () async {
      program(
        ErrorScope.all,
        now: {_fork: 10},
        before: {_fork: 10, _castling: 30},
      );

      expect(messages<ImprovementMessage>(await useCase()), isEmpty);
    });
  });

  test('informational cards come after the trainer cards', () async {
    program(
      ErrorScope.all,
      now: {_fork: 20, _clockLow: 30, _clockCritical: 10},
      before: {_fork: 3, _clockLow: 10, _clockCritical: 30},
    );

    final actions = await useCase();

    expect(actions.map((a) => a.message.runtimeType), [
      TagSuggestionMessage,
      HabitMessage,
      ImprovementMessage,
    ]);
  });
}
