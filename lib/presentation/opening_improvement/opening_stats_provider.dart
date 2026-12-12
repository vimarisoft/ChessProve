import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/domain/entities/opening_move_stat.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part "opening_stats_provider.g.dart";

@riverpod
Future<List<OpeningMoveStat>> openingStats(Ref ref, String fen) {
  final repo = ref.read(databaseRepositoryProvider);
  return repo.getLocalByFen(fen);
}
