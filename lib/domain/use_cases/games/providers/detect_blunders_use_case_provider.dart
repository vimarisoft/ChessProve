import 'package:chess_prove/data/repositories/database_repository_provider.dart';
import 'package:chess_prove/domain/use_cases/games/classify_blunders_use_case.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'detect_blunders_use_case_provider.g.dart';

@riverpod
ClassifyBlundersUseCase detectBlundersUseCase(Ref ref) {
  return ClassifyBlundersUseCase(ref.watch(databaseRepositoryProvider));
}
