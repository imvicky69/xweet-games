class AppConstants {
  AppConstants._();

  static const String appName = 'Xweet Games';
  static const String appVersion = '1.0.0';
  static const String packageName = 'in.xweet.games';

  // Storage Keys
  static const String keySoundEnabled = 'setting_sound_enabled';
  static const String keyHapticsEnabled = 'setting_haptics_enabled';
  static const String keyPlayerName = 'player_display_name';
  static const String keyHighScorePrefix = 'high_score_';

  // Tilt Storage Keys
  static const String keyTiltHighScore = 'tilt_high_score';
  static const String keyTiltMaxHeight = 'tilt_max_height';
  static const String keyTiltGamesPlayed = 'tilt_games_played';
  static const String keyTiltTotalFloors = 'tilt_total_floors';
  static const String keyTiltPerfectDrops = 'tilt_perfect_drops';

  // BINGO Storage Keys
  static const String keyBingoMatchesPlayed = 'bingo_matches_played';
  static const String keyBingoP1Wins = 'bingo_p1_wins';
  static const String keyBingoP2Wins = 'bingo_p2_wins';
  static const String keyBingoDraws = 'bingo_draws';
  static const String keyBingoLastP1Name = 'bingo_last_p1_name';
  static const String keyBingoLastP2Name = 'bingo_last_p2_name';
  static const String keyBingoBotDifficulty = 'bingo_bot_difficulty';
  static const String keyBingoBotPrefix = 'bingo_bot_';
}
