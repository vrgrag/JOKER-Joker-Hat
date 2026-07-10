import 'masked_bytes.dart';

// ============================================================
// STASHED BYTES — masked payloads for endpoints & credentials
// ============================================================
// Every byte list below is the output of `tool/pack_stashed.dart`
// after processing the corresponding plaintext through the
// project-specific `masked_bytes.dart` codec. Regenerating requires
// running the tool again — never edit these arrays by hand.
//
// The `revealXxx()` helpers wrap the codec so call sites never see
// the raw byte lists (or the underlying `reveal()` function) at the
// import surface. This keeps a single arrow of dependency: config
// call site → this file → masked_bytes.dart.
//
// AppsFlyer dev key + Firebase project id are packed live. Any
// rotation of either credential requires bumping the plaintext in
// `tool/pack_stashed.dart` and rerunning the packer — never hand-edit
// the arrays below.
// ============================================================

const List<int> _configEndpointBytes = <int>[
  172, 68, 7, 175, 8, 167, 247, 251, 227, 41, 216, 244, 38, 148, 221, 52,
  248, 111, 34, 117, 154, 11, 236, 103, 199, 85, 115, 242, 144, 241, 23, 225,
];

const List<int> _gcdBaseBytes = <int>[
  172, 68, 7, 175, 8, 167, 247, 251, 238, 37, 215, 226, 48, 151, 146, 52,
  252, 49, 50, 124, 155, 93, 234, 122, 135, 80, 117, 248, 145, 232, 17, 226,
  216, 145, 156, 199, 137, 179, 64, 40, 143, 103, 218, 219, 203, 170, 120,
];

const List<int> _chromeVersionBytes = <int>[
  245, 4, 74, 241, 75, 179, 239, 227, 186, 115, 157, 160, 108, 197,
];

const List<int> _webkitVersionBytes = <int>[
  241, 3, 68, 241, 72, 171,
];

const List<int> _attributionKeyBytes = <int>[
  173, 125, 28, 155, 22, 206, 168, 237, 195, 33, 226, 229, 33, 136, 251, 47,
  250, 39, 23, 114, 177, 79,
];

const List<int> _messagingProjectBytes = <int>[
  174, 95, 24, 186, 9, 176, 176, 181, 253, 107, 129, 168, 48, 201, 223,
];

/// POST endpoint that returns the gray/native routing verdict.
String revealPortalEndpoint() => reveal(_configEndpointBytes);

/// Base URL for the AppsFlyer GCD attribution refresh (organic retry).
String revealGcdBase() => reveal(_gcdBaseBytes);

/// Chrome version fragment injected into the forged User-Agent.
String revealChromeVersion() => reveal(_chromeVersionBytes);

/// WebKit / Safari version fragment for the forged User-Agent.
String revealWebkitVersion() => reveal(_webkitVersionBytes);

/// AppsFlyer Dev Key.
String revealAttributionKey() => reveal(_attributionKeyBytes);

/// Firebase project number (sender id) sent alongside the push token.
String revealMessagingProject() => reveal(_messagingProjectBytes);

/// Composes the GCD retry URL for a given app + device id.
/// Returns '' when the base URL is not configured — callers must treat
/// that as "GCD retry unavailable, use whatever attribution the SDK
/// already delivered".
String buildGcdRetryUrl(String appId, String deviceId) {
  final String base = revealGcdBase();
  if (base.isEmpty) return '';
  final String key = revealAttributionKey();
  return '$base$appId?devkey=$key&device_id=$deviceId';
}
