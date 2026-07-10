// ============================================================
// PORTAL REPLY — parsed verdict from the config endpoint
// ============================================================
// Wire format from the backend is `{ ok, url, expires, message }`.
// Fields are renamed here for readability, but `fromMap` reads the
// original JSON keys verbatim so the backend contract is preserved.
// ============================================================

class PortalReply {
  const PortalReply({
    required this.granted,
    this.destination,
    this.detail,
    this.expiresAtEpoch,
  });

  /// Backend `ok` — true means show the WebView with [destination].
  final bool granted;

  /// Backend `url` — the content URL to display.
  final String? destination;

  /// Backend `message` — diagnostic note (e.g. "organic").
  final String? detail;

  /// Backend `expires` — unix seconds after which [destination]
  /// should be refreshed.
  final int? expiresAtEpoch;

  factory PortalReply.fromMap(Map<String, dynamic> map) {
    return PortalReply(
      granted: map['ok'] as bool? ?? false,
      destination: map['url'] as String?,
      detail: map['message'] as String?,
      expiresAtEpoch: map['expires'] as int?,
    );
  }

  factory PortalReply.dead(String reason) =>
      PortalReply(granted: false, detail: reason);

  bool get hasDestination =>
      destination != null && destination!.isNotEmpty;
}
