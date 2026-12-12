import 'package:chess_prove/core/utils/chess_utils.dart' as chess_utils;
import 'package:chess_prove/domain/entities/engine_variant.dart';

extension UciLinesToEngineVariants on List<String> {
  List<EngineVariant> toEngineVariants(String fen) {
    final rawList = chess_utils.parseRawVariants(this);

    return rawList.map((raw) {
      final uciLine = raw['uciLine'] as String;
      final san =
          chess_utils.uciLineToSan(fen, uciLine) ?? uciLine; // Fallback a UCI

      return EngineVariant(
        fen: fen,
        rank: raw['rank'] as int,
        centipawns: raw['centipawns'] as int,
        mateIn: raw['mateIn'] as int?,
        uciLine: uciLine,
        sanLine: san,
      );
    }).toList();
  }
}
