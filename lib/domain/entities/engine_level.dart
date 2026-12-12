// lib/domain/entities/engine_level.dart

/// The engines the app can play or analyze with.
///
/// The declaration order is the order in which level groups are listed.
enum EngineType {
  maia('Maia'),
  stockfish('Stockfish');

  const EngineType(this.displayName);

  /// Name shown to the user.
  final String displayName;
}

/// A playing strength offered by one engine.
///
/// Each [EngineRepository] lists the levels it supports; a level is only valid
/// for the engine named in [engine]. Two levels are equal when their [id]s are.
class EngineLevel {
  const EngineLevel({
    required this.id,
    required this.label,
    required this.engine,
  });

  /// Stable identifier, unique across engines.
  final String id;

  /// Descriptive name shown directly in the UI.
  final String label;

  /// Engine that plays at this level.
  final EngineType engine;

  @override
  bool operator ==(Object other) => other is EngineLevel && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'EngineLevel($id)';
}
