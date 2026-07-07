/// Central registry of every bundled image asset used by the app.
class AppAssets {
  AppAssets._();

  static const String background = 'assets/Background_RoyalStage.webp';
  static const String luckyStar = 'assets/Collectible_LuckyStar.webp';
  static const String enemyImp = 'assets/Enemy_GreedyImp.webp';
  static const String enemyCrow = 'assets/Enemy_MagicCrow.webp';
  static const String gameName = 'assets/Game_Name.webp';
  static const String hero = 'assets/Hero.webp';
  static const String loadingHorizontal = 'assets/Horizontal_Loading.webp';
  static const String loadingVertical = 'assets/Vertical_Loading.webp';
  static const String icon = 'assets/Icon.png';
  static const String hat = 'assets/Obstacle_FlyingHat.webp';

  /// All images that should be pre-cached before the game becomes playable.
  static const List<String> precacheList = [
    background,
    luckyStar,
    enemyImp,
    enemyCrow,
    gameName,
    hero,
    icon,
    hat,
  ];
}
