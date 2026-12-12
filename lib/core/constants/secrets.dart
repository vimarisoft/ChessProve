import 'package:flutter/foundation.dart';

/// Lichess personal token. Only needed for searching opening statistics,
/// in opening explorer and opening improvement.
const String apiToken = kReleaseMode
    ? ''
    : String.fromEnvironment('LICHESS_TOKEN');
