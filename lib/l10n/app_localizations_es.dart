// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'ChessProve';

  @override
  String get homeNoGames =>
      'Aún no tienes partidas. Carga las más recientes de Lichess.';

  @override
  String homeTagFrequent(String tag, int percent) {
    return '«$tag» está entre los más frecuentes ($percent %) de tus últimos errores graves.';
  }

  @override
  String homeTagFrequentMisses(String tag, int percent) {
    return '«$tag» está entre los más frecuentes ($percent %) de tus últimas omisiones.';
  }

  @override
  String homeTagWorsening(String tag, int previous, int percent) {
    return '«$tag» sube del $previous % al $percent % de tus últimos errores graves.';
  }

  @override
  String homeTagWorseningMisses(String tag, int previous, int percent) {
    return '«$tag» sube del $previous % al $percent % de tus últimas omisiones.';
  }

  @override
  String homeTagFrequentWorsening(String tag, int previous, int percent) {
    return '«$tag» es frecuente y empeora: del $previous % al $percent % de tus últimos errores graves.';
  }

  @override
  String homeTagFrequentWorseningMisses(String tag, int previous, int percent) {
    return '«$tag» es frecuente y empeora: del $previous % al $percent % de tus últimas omisiones.';
  }

  @override
  String homeTagImproving(String tag, int previous, int percent) {
    return '«$tag» baja del $previous % al $percent % de tus últimos errores graves. ¡Buen trabajo!';
  }

  @override
  String homeTagImprovingMisses(String tag, int previous, int percent) {
    return '«$tag» baja del $previous % al $percent % de tus últimas omisiones. ¡Buen trabajo!';
  }

  @override
  String get ecoSuperGroupFlank => 'Aperturas de flanco';

  @override
  String get ecoSuperGroupEnglish => 'Apertura Inglesa';

  @override
  String get ecoSuperGroupIndianFlank => 'Sistemas indios de flanco';

  @override
  String get ecoSuperGroupSemiOpen => 'Aperturas semiabiertas';

  @override
  String get ecoSuperGroupOpen => 'Aperturas abiertas';

  @override
  String get ecoSuperGroupClosed => 'Aperturas cerradas e indias';

  @override
  String get ecoShortA00 => 'Irregular / de flanco';

  @override
  String get ecoShortA04 => 'Réti';

  @override
  String get ecoShortA10 => 'Inglesa';

  @override
  String get ecoShortA40 => 'Peón de dama india';

  @override
  String get ecoShortA51 => 'Gambito Budapest';

  @override
  String get ecoShortA53 => 'India antigua / Benoni / Benko';

  @override
  String get ecoShortA80 => 'Holandesa';

  @override
  String get ecoShortB00 => 'Semiabierta irregular';

  @override
  String get ecoShortB01 => 'Escandinava';

  @override
  String get ecoShortB06 => 'Pirc';

  @override
  String get ecoShortB20 => 'Siciliana';

  @override
  String get ecoShortC00 => 'Francesa';

  @override
  String get ecoShortC20 => 'Juego abierto';

  @override
  String get ecoShortC40 => 'Abierto — Caballos';

  @override
  String get ecoShortC50 => 'Italiana';

  @override
  String get ecoShortC60 => 'Ruy López';

  @override
  String get ecoShortD00 => 'Peón de dama irregular';

  @override
  String get ecoShortD10 => 'Eslava';

  @override
  String get ecoShortD70 => 'Neo-Grünfeld';

  @override
  String get ecoShortD80 => 'Grünfeld';

  @override
  String get ecoShortE00 => 'Catalana';

  @override
  String get ecoShortE12 => 'India de dama';

  @override
  String get ecoShortE60 => 'India de rey';

  @override
  String get ecoNameA00 => 'Aperturas irregulares / de flanco';

  @override
  String get ecoNameA04 => 'Apertura Réti';

  @override
  String get ecoNameA10 => 'Apertura Inglesa';

  @override
  String get ecoNameA40 => 'Peón de dama — sistemas indios';

  @override
  String get ecoNameA51 => 'Gambito Budapest';

  @override
  String get ecoNameA53 => 'India antigua / Benoni / Benko';

  @override
  String get ecoNameA80 => 'Defensa Holandesa';

  @override
  String get ecoNameB00 => 'Semiabierta irregular';

  @override
  String get ecoNameB01 => 'Defensa Escandinava';

  @override
  String get ecoNameB02 => 'Defensa Alekhine';

  @override
  String get ecoNameB06 => 'Defensa Pirc';

  @override
  String get ecoNameB10 => 'Defensa Caro-Kann';

  @override
  String get ecoNameB20 => 'Defensa Siciliana';

  @override
  String get ecoNameC00 => 'Defensa Francesa';

  @override
  String get ecoNameC20 => 'Juego abierto — 1.e4 e5';

  @override
  String get ecoNameC40 => 'Juego abierto — Caballos';

  @override
  String get ecoNameC50 => 'Partida Italiana';

  @override
  String get ecoNameC60 => 'Ruy López (Apertura Española)';

  @override
  String get ecoNameD00 => 'Peón de dama — irregular';

  @override
  String get ecoNameD10 => 'Defensa Eslava';

  @override
  String get ecoNameD20 => 'Gambito de dama aceptado';

  @override
  String get ecoNameD30 => 'Gambito de dama rehusado';

  @override
  String get ecoNameD70 => 'Defensa Neo-Grünfeld';

  @override
  String get ecoNameD80 => 'Defensa Grünfeld';

  @override
  String get ecoNameE00 => 'Apertura Catalana';

  @override
  String get ecoNameE10 => 'Blumenfeld / Bogo-India';

  @override
  String get ecoNameE12 => 'Defensa India de dama';

  @override
  String get ecoNameE20 => 'Defensa Nimzo-India';

  @override
  String get ecoNameE60 => 'Defensa India de rey';

  @override
  String engineLevelBest(String name) {
    return '$name (mejor)';
  }

  @override
  String get drawResultLabel => 'Tablas';

  @override
  String get playerAnonymous => 'Anónimo';

  @override
  String get importProcessing => 'Procesando...';

  @override
  String get actionHide => 'Ocultar';

  @override
  String get importFinished => 'Finalizado.';

  @override
  String get actionClose => 'Cerrar';

  @override
  String errorWithDetail(String detail) {
    return 'Error: $detail';
  }

  @override
  String get statistics => 'Estadísticas';

  @override
  String get filters => 'Filtros';

  @override
  String get unmarkReviewed => 'Quitar revisado';

  @override
  String get markReviewed => 'Marcar revisado';

  @override
  String get markedReviewed => 'Marcado como revisado';

  @override
  String get markedUnreviewed => 'Marcado como no revisado';

  @override
  String get actionRetry => 'Reintentar';

  @override
  String get gamePhase => 'Fase de partida';

  @override
  String get status => 'Estado';

  @override
  String get sortBy => 'Ordenar';

  @override
  String get sortByLoss => 'Por pérdida';

  @override
  String get sortNewest => 'Más reciente';

  @override
  String get sortOldest => 'Más antiguo';

  @override
  String get date => 'Fecha';

  @override
  String get dateFrom => 'Desde';

  @override
  String get clearDateFrom => 'Borrar fecha desde';

  @override
  String get dateTo => 'Hasta';

  @override
  String get clearDateTo => 'Borrar fecha hasta';

  @override
  String get actionApply => 'Aplicar';

  @override
  String get loadingBlunders => 'Cargando errores graves…';

  @override
  String get blunders => 'Errores graves';

  @override
  String get errorUnknown => 'Error desconocido';

  @override
  String lossWithChain(String loss, String chain) {
    return 'Pérdida: $loss ($chain)';
  }

  @override
  String get selectBlunderToReview => 'Selecciona un error para revisarlo';

  @override
  String get noBlundersWithFilters => 'No hay errores graves con estos filtros';

  @override
  String blunderTitle(String move, String color) {
    return 'Error — $move ($color)';
  }

  @override
  String get blunderStatsTitle => 'Estadísticas de errores graves';

  @override
  String get noBlundersForFilter => 'Sin errores graves para este filtro';

  @override
  String get noData => 'Sin datos';

  @override
  String get reviewed => 'Revisados';

  @override
  String get games => 'Partidas';

  @override
  String get blundersPerGame => 'Errores graves / partida';

  @override
  String basedOnBlunders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count errores graves',
      one: '$count error',
    );
    return 'sobre $_temp0';
  }

  @override
  String get tacticalPercentNote =>
      'Un error puede llevar varios temas, por eso los porcentajes pueden sumar más de 100 %.';

  @override
  String moreItems(int count) {
    return '+ $count más';
  }

  @override
  String get showLess => 'Mostrar menos';

  @override
  String get weeklyTrend => 'Tendencia semanal';

  @override
  String get perGameShort => 'Por partida';

  @override
  String get total => 'Total';

  @override
  String weeksShort(int count) {
    return '$count sem.';
  }

  @override
  String get rangeAll => 'Todo';

  @override
  String gamesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count partidas',
      one: '$count partida',
    );
    return '$_temp0';
  }

  @override
  String perGame(String value) {
    return '$value por partida';
  }

  @override
  String get pickStartDate => 'Fecha desde';

  @override
  String get pickEndDate => 'Fecha hasta';

  @override
  String get trainerSetupTitle => 'Configurar entrenamiento';

  @override
  String get order => 'Orden';

  @override
  String get orderRandom => 'Al azar';

  @override
  String get orderMostFailed => 'Más fallados';

  @override
  String get blunderCountLabel => 'Número de errores';

  @override
  String blundersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count errores',
      one: '$count error',
    );
    return '$_temp0';
  }

  @override
  String positionsCountInTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count posiciones en total',
      one: '$count posición en total',
    );
    return '$_temp0';
  }

  @override
  String get reviewStatus => 'Estado de revisión';

  @override
  String get opening => 'Apertura';

  @override
  String get dateRange => 'Rango de fechas';

  @override
  String get noLowerLimit => 'Sin límite inferior';

  @override
  String get actionRemove => 'Eliminar';

  @override
  String get actionPickDate => 'Seleccionar fecha';

  @override
  String get noUpperLimit => 'Sin límite superior';

  @override
  String get startTraining => 'Iniciar entrenamiento';

  @override
  String get noMorePositions => 'No hay más posiciones disponibles.';

  @override
  String positionProgress(int current, int total) {
    return 'Posición $current / $total';
  }

  @override
  String blundersDetectedPct(int pct) {
    return '$pct% errores detectados';
  }

  @override
  String get wasThisMoveABlunder => '¿Fue esta jugada (flecha) un error?';

  @override
  String get yes => 'Sí';

  @override
  String get no => 'No';

  @override
  String answerCorrectWasBlunder(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'missed': 'una omisión',
      'other': 'un error propio',
    });
    return 'Correcto · era $_temp0';
  }

  @override
  String get answerCorrectNotBlunder => 'Correcto · no era un error.';

  @override
  String answerWrongWasBlunder(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'missed': 'una omisión',
      'other': 'un error propio',
    });
    return 'Incorrecto · era $_temp0';
  }

  @override
  String get answerWrongNotBlunder => 'Incorrecto · no era un error.';

  @override
  String get wasMissedOpportunity => 'Era una omisión. ';

  @override
  String get wasOwnBlunder => 'Era un error propio. ';

  @override
  String get markedAsUnreviewedNote => 'Se ha marcado como no revisada.';

  @override
  String get markedAsReviewedNote => 'Se ha marcado como revisada.';

  @override
  String get endSession => 'Terminar sesión';

  @override
  String get actionContinue => 'Continuar';

  @override
  String get noPositionsFound =>
      'No se encontraron posiciones con estos criterios. Prueba a cambiar los filtros.';

  @override
  String errorLoadingPositions(String error) {
    return 'Error cargando posiciones: $error';
  }

  @override
  String get sessionCompleted => 'Sesión completada';

  @override
  String positionsAnalyzed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count posiciones analizadas',
      one: '$count posición analizada',
    );
    return '$_temp0';
  }

  @override
  String get overallAccuracy => 'Precisión global';

  @override
  String positionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count posiciones',
      one: '$count posición',
    );
    return '$_temp0';
  }

  @override
  String get blundersDetected => 'Errores detectados';

  @override
  String blundersRecognized(int correct, int shown) {
    String _temp0 = intl.Intl.pluralLogic(
      shown,
      locale: localeName,
      other: '$shown errores reconocidos',
      one: '$shown error reconocido',
    );
    return '$correct de $_temp0';
  }

  @override
  String get correctMoves => 'Jugadas correctas';

  @override
  String correctMovesRecognized(int correct, int shown) {
    String _temp0 = intl.Intl.pluralLogic(
      shown,
      locale: localeName,
      other: '$shown correctas reconocidas',
      one: '$shown correcta reconocida',
    );
    return '$correct de $_temp0';
  }

  @override
  String get newSession => 'Nueva sesión';

  @override
  String get actionExit => 'Salir';

  @override
  String get resultsMessageExcellent =>
      'Excelente reconocimiento de errores. Tus patrones están bien interiorizados.';

  @override
  String get resultsMessageGood =>
      'Buen trabajo. Sigue practicando y los patrones que fallaste se fijarán progresivamente.';

  @override
  String get resultsMessageOnTrack =>
      'Vas por buen camino. Los errores que no reconociste volverán a aparecer en la revisión.';

  @override
  String get resultsMessageKeepPracticing =>
      'Este entrenamiento ayuda a identificar patrones. Con más práctica irás mejorando el reconocimiento.';

  @override
  String get blunderTrainerTitle => 'Entrenamiento de errores';

  @override
  String trainingProgress(int current, int total) {
    return 'Entrenamiento  $current/$total';
  }

  @override
  String get training => 'Entrenamiento';

  @override
  String get trainingResults => 'Resultados del entrenamiento';

  @override
  String get endTrainingQuestion => '¿Terminar el entrenamiento?';

  @override
  String get endTrainingBody =>
      'Se mostrará el resumen con las posiciones ya respondidas.';

  @override
  String get actionCancel => 'Cancelar';

  @override
  String get actionFinish => 'Terminar';

  @override
  String get blunderTrainerIntro =>
      'Se te mostrarán posiciones de tus propias partidas. En cada una verás la jugada que hiciste (flecha naranja) y tendrás que decidir si fue un error o no.\n\nAl 50% serán errores reales y al 50% jugadas correctas, mezcladas aleatoriamente. Tras responder podrás explorar la posición libremente, usar el motor y ver el análisis.';

  @override
  String get preparingPositions => 'Preparando posiciones…';

  @override
  String get setupAndStart => 'Configurar y comenzar';

  @override
  String seenTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Visto $count veces',
      one: 'Visto 1 vez',
    );
    return '$_temp0';
  }

  @override
  String correctTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Acertado $count veces',
      one: 'Acertado 1 vez',
    );
    return '$_temp0';
  }

  @override
  String get successRate => 'Acierto';

  @override
  String get loadingGames => 'Cargando partidas...';

  @override
  String get noGamesSaved => 'No hay partidas guardadas';

  @override
  String get importNow => 'Importar ahora';

  @override
  String get importGames => 'Importar partidas';

  @override
  String get lichessUser => 'Usuario de Lichess';

  @override
  String get typeYourUsername => 'Escribe tu usuario';

  @override
  String get otherOption => 'Otro...';

  @override
  String get typeTheUsername => 'Escribe el usuario';

  @override
  String errorLoadingAliases(String error) {
    return 'Error al cargar alias: $error';
  }

  @override
  String get mode => 'Modo';

  @override
  String get modeNewer => 'Más recientes (posteriores)';

  @override
  String get modeOlder => 'Más antiguas (anteriores)';

  @override
  String get numberOfGames => 'Número de partidas';

  @override
  String get startDateNotSelected => 'Fecha inicio: no seleccionada';

  @override
  String startDateValue(String date) {
    return 'Fecha inicio: $date';
  }

  @override
  String get endDateNotSelected => 'Fecha fin: no seleccionada';

  @override
  String endDateValue(String date) {
    return 'Fecha fin: $date';
  }

  @override
  String get usernameEmpty => 'El usuario no puede estar vacío';

  @override
  String get bothDatesRequired => 'Debes especificar ambas fechas';

  @override
  String get actionImport => 'Importar';

  @override
  String get gameRated => 'Puntuada';

  @override
  String get gameUnrated => 'Casual';

  @override
  String get sideWhite => 'Blancas';

  @override
  String get sideBlack => 'Negras';

  @override
  String get clock => 'Reloj';

  @override
  String get accuracy => 'Precisión';

  @override
  String gameBadgeOwnBlunders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count errores propios',
      one: '$count error propio',
    );
    return '$_temp0';
  }

  @override
  String gameBadgeMissedOpportunities(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count omisiones',
      one: '$count omisión',
    );
    return '$_temp0';
  }

  @override
  String get gameBadgeNoBlunders => 'Sin errores graves';

  @override
  String gameBadgeUnreviewed(int count) {
    return '$count sin revisar';
  }

  @override
  String gameBadgeOpeningImprovements(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mejoras en apertura',
      one: '$count mejora en apertura',
    );
    return '$_temp0';
  }

  @override
  String get noBlundersDetected => 'Sin errores detectados';

  @override
  String get noOpeningImprovements => 'Sin mejoras en apertura detectadas';

  @override
  String get openingImprovements => 'Mejoras en apertura';

  @override
  String get reviewedSingle => 'Revisado';

  @override
  String get unreviewed => 'Sin revisar';

  @override
  String get moreOptions => 'Más opciones';

  @override
  String get actionBack => 'Volver';

  @override
  String get noGamesImported => 'Sin partidas importadas';

  @override
  String get importGamesHint =>
      'Importa partidas desde la pantalla anterior\npara ver tus estadísticas.';

  @override
  String get errorLoadingStats => 'Error al cargar estadísticas';

  @override
  String get byColor => 'Por color';

  @override
  String get resultWins => 'Victorias';

  @override
  String winsDrawsLossesShort(int wins, int draws, int losses) {
    return '$wins V  $draws E  $losses D';
  }

  @override
  String get summary => 'Resumen';

  @override
  String reviewedGamesWithPct(int count, String pct) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count revisadas',
      one: '$count revisada',
    );
    return '$_temp0 ($pct)';
  }

  @override
  String favoriteGamesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count favoritas',
      one: '$count favorita',
    );
    return '$_temp0';
  }

  @override
  String get resultDraws => 'Empates';

  @override
  String get resultLosses => 'Derrotas';

  @override
  String get byAlias => 'Por alias';

  @override
  String get results => 'Resultados';

  @override
  String get winRatePct => 'Victorias %';

  @override
  String get trainerAnalyzing => 'Analizando …';

  @override
  String get trainerGreatPrediction => 'Estupenda predicción.';

  @override
  String trainerGoodPrediction(String loss) {
    return 'Buena predicción (-$loss).';
  }

  @override
  String trainerBetterMovesExist(String loss) {
    return 'Hay mejores jugadas (-$loss).';
  }

  @override
  String get trainerGreatMove => 'Estupenda jugada.';

  @override
  String trainerGoodMove(String loss) {
    return 'Buena jugada (-$loss).';
  }

  @override
  String get trainerStep1Prompt =>
      '1: ¿Qué quiere? Si le tocase jugar, ¿qué jugaría?';

  @override
  String get trainerStep2Prompt => '2: ¿Qué quiero? ¡Sin dejarme piezas!.';

  @override
  String get trainerComputingOpponentMove => 'Calculando jugada del oponente.';

  @override
  String get trainerGameOver => 'Final de partida.';

  @override
  String get actionRestart => 'Reiniciar';

  @override
  String get arrows => 'Mostrar';

  @override
  String get habitTrainerTitle => 'Entrenamiento de hábitos';

  @override
  String get actionAbandon => 'Abandonar';

  @override
  String get abandonGameTitle => 'Abandonar partida';

  @override
  String get abandonGameBody =>
      '¿Seguro que quieres abandonar? Podrás analizar la partida después.';

  @override
  String get habitChooseColor => '¿Con qué color quieres entrenar hábitos?';

  @override
  String get opponentLevel => 'Nivel de juego del oponente';

  @override
  String get actionStart => 'Comenzar';

  @override
  String get homeGreeting => 'Hola';

  @override
  String get homeSectionView => 'Ver';

  @override
  String get homeBlunders => 'Errores graves';

  @override
  String get homeSectionTrain => 'Entrenar';

  @override
  String get homeBlunderTrainer => 'Entrenador de errores';

  @override
  String get homeOpeningTrainer => 'Entrenador de aperturas';

  @override
  String get homeHabitTrainer => 'Entrenador de hábitos';

  @override
  String get homeActionsLoadError => 'No se pudieron cargar las acciones';

  @override
  String filtersWithCount(int count) {
    return 'Filtros ($count)';
  }

  @override
  String get openings => 'Aperturas';

  @override
  String get selectPositionToAnalyze =>
      'Selecciona una posición para analizarla';

  @override
  String get sortByImprovement => 'Por mejora';

  @override
  String get sortByOccurrences => 'Por ocurrencias';

  @override
  String get filterAll => 'Todas';

  @override
  String get speedRapid => 'Rápida';

  @override
  String get speedClassical => 'Clásica';

  @override
  String get speed => 'Velocidad';

  @override
  String get userColor => 'Color del usuario';

  @override
  String get minimumGames => 'Mínimo de partidas';

  @override
  String get noPositionsWithOpeningData =>
      'No hay posiciones con datos de apertura';

  @override
  String openingMoveTitle(String move, String color) {
    return 'Apertura — $move ($color)';
  }

  @override
  String get errorGeneric => 'Error';

  @override
  String get backToGame => 'Volver a la partida';

  @override
  String get noGamesForPosition =>
      'No se encontraron partidas para esta posición';

  @override
  String get errorApplyingOpponentMove =>
      'Error al aplicar la jugada del contrario.';

  @override
  String get openingTrainerTitle => 'Entrenamiento de aperturas';

  @override
  String get positionStatistics => 'Estadísticas de esta posición';

  @override
  String get loadingStatistics => 'Cargando estadísticas…';

  @override
  String get opponentThinking => 'El contrario está pensando…';

  @override
  String get noLichessStatsForMove =>
      'No hay estadísticas en Lichess para la jugada';

  @override
  String get moveOpponent => 'Mover contrario';

  @override
  String get notTheBestMove => 'No es la mejor jugada';

  @override
  String get noLichessStatsForYourMove =>
      'No hay estadísticas en Lichess para tu jugada.';

  @override
  String get playedMostWinningLine =>
      'Has jugado la línea que más victorias tiene';

  @override
  String get playedGoodWinRateLine =>
      'Has jugado una línea con buen porcentaje de victorias';

  @override
  String get playedNotTopWinning => 'Tu jugada no es de las que más ganan';

  @override
  String get yourTurnBestMove => 'Tu turno — ¿cuál es la mejor jugada?';

  @override
  String get noLichessDataForPosition =>
      'No hay datos de Lichess para esta posición.';

  @override
  String get endOfOpeningTree => 'Has llegado al final del árbol de apertura.';

  @override
  String get backToMenu => 'Volver al menú';

  @override
  String get playFromHere => 'Jugar desde aquí';

  @override
  String openingHistory(int seen, String pct, int correct) {
    String _temp0 = intl.Intl.pluralLogic(
      seen,
      locale: localeName,
      other: '$seen veces',
      one: '$seen vez',
    );
    return 'Historial: vista $_temp0 · Acierto $pct ($correct/$seen)';
  }

  @override
  String get importFetchingList => 'Obteniendo lista de partidas...';

  @override
  String importingGames(int count, int total) {
    return 'Importando partidas: $count/$total';
  }

  @override
  String importedGamesAnalyzingOpenings(int count, String dates) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Importadas $count partidas',
      one: 'Importada $count partida',
    );
    return '$_temp0$dates. Analizando aperturas';
  }

  @override
  String importedGames(int count, String dates) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Importadas $count partidas',
      one: 'Importada $count partida',
    );
    return '$_temp0$dates.';
  }

  @override
  String analyzingOpenings(int count, int total) {
    return 'Analizando aperturas: $count/$total';
  }

  @override
  String openingsAnalyzedIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count partidas',
      one: '$count partida',
    );
    return 'Analizada la apertura en $_temp0.';
  }

  @override
  String datesFromTo(String first, String last) {
    return ' desde $first hasta $last';
  }

  @override
  String get actionPrevious => 'Anterior';

  @override
  String get actionNext => 'Siguiente';

  @override
  String get noItems => 'No hay elementos';

  @override
  String get selectItemForDetail =>
      'Selecciona un elemento para ver el detalle';

  @override
  String get flipBoard => 'Girar tablero';

  @override
  String get hideSolution => 'Ocultar solución';

  @override
  String get showSolution => 'Ver solución';

  @override
  String get disableEngine => 'Desactivar motor';

  @override
  String get enableEngine => 'Activar motor';

  @override
  String get viewOnLichess => 'Ver en Lichess';

  @override
  String get trainFromHere => 'Entrenar desde aquí';

  @override
  String get couldNotOpenLichess => 'No se pudo abrir Lichess';

  @override
  String get backToPosition => 'Volver a la posición';

  @override
  String get engineStarting => 'Iniciando motor…';

  @override
  String get engineAnalyzing => 'Analizando…';

  @override
  String get lossMate => 'mate';

  @override
  String get lossMateMissed => 'mate perdido';

  @override
  String openingMoveInfo(
    String moveSan,
    String timesPlayed,
    String totalGames,
    int playedPct,
    int winPct,
    int winPctBefore,
    int winPctDiff,
  ) {
    return '$moveSan se jugó $timesPlayed veces de un total de $totalGames ($playedPct%).  $winPct% de victorias ($winPctBefore% antes (diferencia $winPctDiff%)).';
  }

  @override
  String get tagCategoryOrigin => 'Origen del error';

  @override
  String get tagCategoryMaterialLoss => 'Impacto material';

  @override
  String get tagCategoryAdvantage => 'Situación previa';

  @override
  String get tagCategoryThinkTime => 'Tiempo pensado';

  @override
  String get tagCategoryTacticalTheme => 'Tema táctico';

  @override
  String get tagCategoryEndgameType => 'Tipo de final';

  @override
  String get tagGroupMotifs => 'Motivos básicos';

  @override
  String get tagGroupAdvanced => 'Motivos avanzados';

  @override
  String get tagGroupMates => 'Mates';

  @override
  String get tagGroupMateThemes => 'Patrones de mate';

  @override
  String get tagGroupSpecialMoves => 'Movimientos especiales';

  @override
  String get tagGroupNotEmitted => 'No emitidos';

  @override
  String get tagOriginOwn => 'Error propio';

  @override
  String get missedOpportunity => 'Omisión';

  @override
  String get unclassified => 'Sin clasificar';

  @override
  String get tagLossInOneMove => '1 jugada';

  @override
  String get tagLossInTwoMoves => '2 jugadas';

  @override
  String get tagLossInThreeMoves => '3 jugadas';

  @override
  String get tagLossNone => 'Sin pérdida';

  @override
  String get undetermined => 'Sin determinar';

  @override
  String get tagAdvantageClearlyWinning => 'Ganando claramente';

  @override
  String get tagAdvantageBetter => 'Mejor';

  @override
  String get tagAdvantageEqual => 'Igualado';

  @override
  String get tagAdvantageWorse => 'Peor';

  @override
  String get tagAdvantageClearlyLosing => 'Perdiendo claramente';

  @override
  String get tagClockCritical => 'Apuros de tiempo';

  @override
  String get tagClockLow => 'Poco tiempo';

  @override
  String get tagClockComfortable => 'Tiempo de sobra';

  @override
  String get tagThinkInstant => 'Jugada instantánea';

  @override
  String get tagThinkNormal => 'Tiempo normal';

  @override
  String get tagThinkLong => 'Pensó mucho';

  @override
  String get tagTacticalAdvancedPawn => 'Peón avanzado';

  @override
  String get tagTacticalAttackingF2F7 => 'Ataque a f2/f7';

  @override
  String get tagTacticalCapturingDefender => 'Capturar defensor';

  @override
  String get tagTacticalDiscoveredAttack => 'Ataque descubierto';

  @override
  String get tagTacticalDoubleCheck => 'Jaque doble';

  @override
  String get tagTacticalExposedKing => 'Rey expuesto';

  @override
  String get tagTacticalFork => 'Horquilla';

  @override
  String get tagTacticalHangingPiece => 'Pieza colgada';

  @override
  String get tagTacticalKingsideAttack => 'Ataque al flanco de rey';

  @override
  String get tagTacticalPin => 'Clavada';

  @override
  String get tagTacticalQueensideAttack => 'Ataque al flanco de dama';

  @override
  String get tagTacticalSacrifice => 'Sacrificio';

  @override
  String get tagTacticalSkewer => 'Enfilada';

  @override
  String get tagTacticalTrappedPiece => 'Pieza atrapada';

  @override
  String get tagTacticalAttraction => 'Atracción';

  @override
  String get tagTacticalClearance => 'Despeje';

  @override
  String get tagTacticalCollinearMove => 'Jugada colineal';

  @override
  String get tagTacticalDefensiveMove => 'Jugada defensiva';

  @override
  String get tagTacticalDeflection => 'Desvío';

  @override
  String get tagTacticalInterference => 'Interferencia';

  @override
  String get tagTacticalIntermezzo => 'Jugada intermedia';

  @override
  String get tagTacticalQuietMove => 'Jugada tranquila';

  @override
  String get tagTacticalXRayAttack => 'Ataque rayos X';

  @override
  String get tagTacticalMate => 'Mate';

  @override
  String get tagTacticalMateIn1 => 'Mate en 1';

  @override
  String get tagTacticalMateIn2 => 'Mate en 2';

  @override
  String get tagTacticalMateIn3 => 'Mate en 3';

  @override
  String get tagTacticalMateIn4 => 'Mate en 4';

  @override
  String get tagTacticalMateIn5 => 'Mate en 5';

  @override
  String get tagTacticalAnastasiaMate => 'Mate de Anastasia';

  @override
  String get tagTacticalArabianMate => 'Mate árabe';

  @override
  String get tagTacticalBackRankMate => 'Mate del pasillo';

  @override
  String get tagTacticalBodenMate => 'Mate de Boden';

  @override
  String get tagTacticalDoubleBishopMate => 'Mate de los dos alfiles';

  @override
  String get tagTacticalDovetailMate => 'Mate de cola de milano';

  @override
  String get tagTacticalHookMate => 'Mate del gancho';

  @override
  String get tagTacticalSmotheredMate => 'Mate de la coz';

  @override
  String get tagTacticalCastling => 'Enroque';

  @override
  String get tagTacticalEnPassant => 'Al paso';

  @override
  String get tagTacticalPromotion => 'Promoción';

  @override
  String get tagTacticalUnderPromotion => 'Subpromoción';

  @override
  String get tagTacticalZugzwang => 'Zugzwang';

  @override
  String get tagTacticalAdvantage => 'Ventaja';

  @override
  String get tagTacticalCrushing => 'Aplastante';

  @override
  String get tagTacticalEquality => 'Igualdad';

  @override
  String get tagTacticalLong => 'Larga';

  @override
  String get tagTacticalOneMove => 'Una jugada';

  @override
  String get tagTacticalShort => 'Corta';

  @override
  String get tagTacticalVeryLong => 'Muy larga';

  @override
  String get tagTacticalUnclassified => 'Sin tema detectado';

  @override
  String get tagEndgameBishop => 'Final de alfiles';

  @override
  String get tagEndgameKnight => 'Final de caballos';

  @override
  String get tagEndgamePawn => 'Final de peones';

  @override
  String get tagEndgameQueen => 'Final de damas';

  @override
  String get tagEndgameQueenRook => 'Final de dama y torre';

  @override
  String get tagEndgameRook => 'Final de torres';

  @override
  String get tagEndgameUnclassified => 'Sin final detectado';

  @override
  String get tagShortOriginOwn => 'Error';

  @override
  String get tagShortLossInOneMove => 'En 1';

  @override
  String get tagShortLossInTwoMoves => 'En 2';

  @override
  String get tagShortLossInThreeMoves => 'En 3';

  @override
  String get tagShortAdvantageClearlyWinning => 'Ganando';

  @override
  String get tagShortClockCritical => 'Apuros';

  @override
  String get tagShortThinkInstant => 'Instantánea';

  @override
  String lossValue(String loss) {
    return 'Pérdida: $loss';
  }

  @override
  String timeAfterMove(String time) {
    return 'Tiempo tras jugar: $time';
  }

  @override
  String get commentLabel => 'Comentario:';

  @override
  String get suggestedVariationLabel => 'Variación sugerida:';

  @override
  String get reviewedFilterAll => 'Todos';

  @override
  String get reviewedFilterNew => 'No entrenados';

  @override
  String get phaseMiddlegame => 'Medio juego';

  @override
  String get phaseEndgame => 'Final';

  @override
  String get filtersAndSort => 'Filtros y orden';

  @override
  String accuracyValue(String value) {
    return 'Precisión $value';
  }

  @override
  String optimalMovePct(String pct) {
    return 'Jugada óptima  $pct%';
  }

  @override
  String get pctWinShort => '%Vic';

  @override
  String get pctDrawShort => '%Emp';

  @override
  String get pctLossShort => '%Der';

  @override
  String get chooseColorToTrain => '¿Con qué color quieres entrenar?';

  @override
  String cpDifference(String delta) {
    return 'Diferencia: $delta cp';
  }

  @override
  String get errorLichessRateLimit =>
      'Has alcanzado el límite de peticiones a Lichess. Inténtalo de nuevo en un minuto.';

  @override
  String errorLichessWaitSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Espera $count segundos más antes de volver a intentarlo.',
      one: 'Espera $count segundo más antes de volver a intentarlo.',
    );
    return '$_temp0';
  }

  @override
  String errorImportTooMany(int max) {
    return 'No se pueden importar más de $max partidas de una vez. Reduce el número de partidas o el rango de fechas.';
  }

  @override
  String get errorLichessNotFound => 'No se encontró el usuario en Lichess.';

  @override
  String get errorLichessApi =>
      'No se pudo contactar con Lichess. Comprueba tu conexión e inténtalo de nuevo.';

  @override
  String onlyAnalyzedNote(int max) {
    return 'Solo se importan partidas analizadas en Lichess. Máximo: $max';
  }

  @override
  String get trendsTitle => 'Tendencias de errores';

  @override
  String get trendsMenuLabel => 'Tendencias';

  @override
  String get trendsScopeAll => 'Todos';

  @override
  String trendsComparing(int current, int previous) {
    return 'Últimos $current errores frente a los $previous anteriores.';
  }

  @override
  String get trendsColumnNow => 'Ahora';

  @override
  String get trendsColumnBefore => 'Antes';

  @override
  String get trendsColumnChange => 'Cambio';

  @override
  String get trendsEmpty => 'Aún no hay errores que comparar.';

  @override
  String get trendsSmallSample =>
      'Muestra pequeña: todavía no se puede comparar con el periodo anterior.';

  @override
  String get trendsMultiValued =>
      'Un error puede tener varios tipos, así que los porcentajes pueden sumar más del 100 %.';

  @override
  String get analyzing => 'Analizando tu ajedrez...';

  @override
  String get homeForYou => 'Para ti';

  @override
  String get homeSectionTrainSubtitle =>
      'Practica con tus propios errores o fija hábitos';

  @override
  String get homeSectionViewSubtitle => 'Consulta tus partidas y errores';

  @override
  String get homeViewGames => 'Visor de partidas';

  @override
  String get homeViewBlunders => 'Visor de errores graves';

  @override
  String get homeViewOpenings => 'Visor de aperturas';

  @override
  String get homeActionTrain => 'Entrenar';

  @override
  String get homeActionViewErrors => 'Ver errores';

  @override
  String get homeActionImport => 'Importar partidas';

  @override
  String get errorActionsTitle => 'Errores seleccionados';

  @override
  String get trendsTapToTrainOrView =>
      'Pulsa una etiqueta para entrenarla o ver sus errores.';

  @override
  String get trendsTapToView => 'Pulsa una etiqueta para ver sus errores.';

  @override
  String get blunderTrainerNoGames =>
      'Todavía no tienes partidas importadas. Importa algunas para entrenar con tus propios errores.';

  @override
  String get clearFilters => 'Borrar filtros';

  @override
  String get appTagline => 'Mejora tu ajedrez';

  @override
  String get aboutCredits =>
      'Partidas de Lichess. Análisis con Stockfish y Lc0. Redes Maia de la Universidad de Toronto (CSSLab).';

  @override
  String get aboutSourceCode => 'Código fuente (AGPL-3.0)';

  @override
  String get success => '¡Acierto!';

  @override
  String get yourTurn => 'Tu turno — ¿cuál es la mejor jugada?';
}
