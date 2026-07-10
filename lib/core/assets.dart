// ============================================================
// AppAssets — centralized asset paths
// ============================================================
// Every asset path used anywhere in the app goes through the constants
// below — no raw `Image.asset('assets/…')` calls at widget layer. That
// keeps a per-project folder rename to a single-file change.
//
// The folder segments (`_brand`, `_gameplay`, `_stagePack`) are the
// primary fingerprint tell — each project MUST pick unique names.
// See `.cursor/rules/custom_screens.md` § "[FINGERPRINT] Rename the
// asset addon folder per project".
// ============================================================

class AppAssets {
  AppAssets._();

  // Fingerprint-safe folder segments — do not reuse in another project.
  static const String _brand = 'assets/brand';
  static const String _gameplay = 'assets/gameplay';
  static const String _stagePack = 'assets/jhat_stage_pack';

  // ─────────────────────────────────────────────────────────
  // Native game (white part) — carnival / royal stage art
  // ─────────────────────────────────────────────────────────
  static const String background = '$_gameplay/Background_RoyalStage.webp';
  static const String luckyStar = '$_gameplay/Collectible_LuckyStar.webp';
  static const String enemyImp = '$_gameplay/Enemy_GreedyImp.webp';
  static const String enemyCrow = '$_gameplay/Enemy_MagicCrow.webp';
  static const String hero = '$_gameplay/Hero.webp';
  static const String hat = '$_gameplay/Obstacle_FlyingHat.webp';

  // ─────────────────────────────────────────────────────────
  // Brand — used across menu / dialogs and launcher generation
  // ─────────────────────────────────────────────────────────
  static const String gameName = '$_brand/Game_Name.webp';
  static const String menuIcon = '$_brand/joker_menu_icon.png';

  // ─────────────────────────────────────────────────────────
  // Gray-mode stage backgrounds (orientation-aware)
  // ─────────────────────────────────────────────────────────
  static const String loadingVertical = '$_stagePack/Vertical_Loading.webp';
  static const String loadingHorizontal = '$_stagePack/Horizontal_Loading.webp';
  static const String noWifiVertical = '$_stagePack/Vertical_NoWifi.webp';
  static const String noWifiHorizontal = '$_stagePack/Horizontal_NoWifi.webp';
  static const String notifyVertical = '$_stagePack/Vertical_Notification.webp';
  static const String notifyHorizontal =
      '$_stagePack/Horizontal_Notification.webp';

  /// Bundle of images to precache before the native game becomes
  /// interactive. Router calls this once we know we're routing native.
  static const List<String> precacheList = <String>[
    background,
    luckyStar,
    enemyImp,
    enemyCrow,
    gameName,
    hero,
    hat,
    menuIcon,
  ];
}
