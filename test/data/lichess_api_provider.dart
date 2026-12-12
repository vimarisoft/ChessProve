import 'package:chess_prove/data/datasources/remote/lichess_api_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_prove/core/constants/app_info.dart';

void main() {
  test('Dio sends an identifying User-Agent', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final headers = container.read(dioProvider).options.headers;
    expect(headers['User-Agent'], kUserAgent);
  });
}
