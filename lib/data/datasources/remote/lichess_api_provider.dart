import 'package:chess_prove/core/constants/app_info.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:dio/dio.dart';
import 'lichess_api_client.dart';

part 'lichess_api_provider.g.dart';

@Riverpod(keepAlive: true)
Dio dio(Ref ref) {
  return Dio(
    BaseOptions(
      baseUrl: 'https://lichess.org',
      headers: {'Accept': 'application/x-ndjson', 'User-Agent': kUserAgent},
    ),
  );
}

///Keep alive to be able to store too many request session information
@Riverpod(keepAlive: true)
LichessApiClient lichessApiClient(Ref ref) {
  return LichessApiClient(dio: ref.read(dioProvider));
}
