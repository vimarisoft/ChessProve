import 'package:chess_prove/data/datasources/remote/lichess_api_provider.dart';
import 'package:chess_prove/data/repositories/lichess_api_repository_impl.dart';
import 'package:chess_prove/domain/repositories/lichess_api_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'lichess_api_repository_provider.g.dart';

@riverpod
LichessApiRepository lichessApiRepository(Ref ref) {
  return LichessApiRepositoryImpl(
    apiClient: ref.read(lichessApiClientProvider),
  );
}
