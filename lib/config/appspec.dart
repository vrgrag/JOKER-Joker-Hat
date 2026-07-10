import '../cipher/stashed_bytes.dart';
import 'portal_links.dart';

// ============================================================
// APP SPEC — single access point for identity + endpoints
// ============================================================
// Plain identity lives in `const` fields; endpoints/credentials are
// resolved lazily through the masked-bytes codec so plaintext never
// lands as a string literal in the compiled binary.
//
// Any consumer that would otherwise import raw links or reveal helpers
// goes through `AppSpec` instead — that guarantees a single point of
// truth for every re-branding pass (change here, propagate everywhere).
// ============================================================

class AppSpec {
  AppSpec._();

  // ─────────────────────────────────────────────────────────
  // Identity
  // ─────────────────────────────────────────────────────────
  // MUST stay identical across:
  //   • android/app/build.gradle.kts → applicationId + namespace
  //   • android/app/src/main/kotlin/**/MainActivity.kt package
  //   • android/app/google-services.json → package_name (once added)
  //   • AndroidManifest.xml android:label
  //
  // Rename requires touching all of the above in one atomic pass —
  // there is intentionally no runtime fallback if they drift.
  static const String bundleKey = 'com.jokyhat.jokerhattoss';
  static const String storeKey = 'com.jokyhat.jokerhattoss';
  static const String humanName = 'Joker Hat';

  /// iOS numeric App Store id (unused on Android — kept for symmetry
  /// with the shared attribution body).
  static const String iosStoreDigits = '';

  // ─────────────────────────────────────────────────────────
  // Endpoints & credentials (resolved on read)
  // ─────────────────────────────────────────────────────────
  static String get portalEndpoint => revealPortalEndpoint();
  static String get attributionKey => revealAttributionKey();
  static String get messagingProject => revealMessagingProject();

  // ─────────────────────────────────────────────────────────
  // Public URLs (plaintext by design — see portal_links.dart)
  // ─────────────────────────────────────────────────────────
  static const String privacyUrl = jokerPrivacyUrl;
  static const String supportUrl = jokerSupportUrl;
  static const String homeUrl = jokerHomeUrl;

  // ─────────────────────────────────────────────────────────
  // Timing knobs (seconds)
  // ─────────────────────────────────────────────────────────
  /// Re-prompt the push permission this many seconds after a Skip.
  /// TZ mandates a 3-day cooldown; changing this value requires
  /// manager approval.
  static const int notifyCooldownSeconds = 3 * 24 * 60 * 60;

  /// How long we wait before treating an "Organic" first-shot
  /// attribution as a false-positive and re-querying via GCD.
  static const int organicRetryDelay = 5;

  /// Timeout for the portal POST — matches TZ §"Config Request".
  static const int portalTimeoutSeconds = 15;
}
