class AppConstants {
  AppConstants._();

  static const String appName = 'Xweet Games';
  static const String appVersion = '1.1.0';
  static const String packageName = 'in.xweet.games';
  static const String appConfigEndpoint =
      'https://api.xweet.in/v1/apps/xweetgames/config';
  static const String defaultPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=in.xweet.games';

  // App Remote Config Cache Keys
  static const String keyAppConfigLastCheckDate = 'app_config_last_check_date';
  static const String keyAppConfigLastPromptDate = 'app_config_last_prompt_date';
  static const String keyAppConfigCachedJson = 'app_config_cached_json';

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

  // Arrow Escape Storage Keys
  static const String keyArrowEscapeCurrentLevel = 'arrow_escape_current_level';
  static const String keyArrowEscapeHighestLevel = 'arrow_escape_highest_level';
  static const String keyArrowEscapeLevelsCompleted = 'arrow_escape_levels_completed';
  static const String keyArrowEscapeClearedIds = 'arrow_escape_cleared_ids';
  static const String keyArrowEscapeActiveMoves = 'arrow_escape_active_moves';
  static const String keyArrowEscapeActiveLives = 'arrow_escape_active_lives';
}
