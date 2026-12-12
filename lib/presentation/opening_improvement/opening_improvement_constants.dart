/// Central place for every tunable constant used in opening improvement.

library;

/// Minimum frequency a move must have in the statistics to be considered
/// a better move or a improvable move
const int minFreqInOpeningStats = 10;

///Minimum relative improvement required for a
///move to be considered a opening improvement.

const int minImprovementPercent = 20;

///Maximum number of arrows corresponding to opening statistics
///to show in the  board

const int maxOpeningArrows = 5;
