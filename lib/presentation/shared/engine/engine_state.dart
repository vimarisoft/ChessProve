import 'package:chess_prove/domain/entities/engine_variant.dart';

enum EngineStatus { idle, starting, analyzing, ready, error }

class EngineState {
  final EngineStatus status;
  final List<EngineVariant> variants;
  final String? error;

  const EngineState({
    this.status = EngineStatus.idle,
    this.variants = const [],
    this.error,
  });

  bool get isEnabled => status != EngineStatus.idle;

  EngineState copyWith({
    EngineStatus? status,
    List<EngineVariant>? variants,
    String? error,
  }) => EngineState(
    status: status ?? this.status,
    variants: variants ?? this.variants,
    error: error ?? this.error,
  );
}
