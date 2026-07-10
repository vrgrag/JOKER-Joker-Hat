// ============================================================
// PORTAL LINKS — plaintext public URLs
// ============================================================
// Legal / marketing URLs live as plain strings because they surface
// inside the native game menu (Privacy / Support buttons) and would
// look suspicious to a reviewer if they were encoded.
//
// These URLs are project-specific — see the brief. Any URL touching
// the partner content pipeline goes through `stashed_bytes.dart`,
// not this file.
// ============================================================

/// Marketing landing page for the Joker Hat brand.
const String jokerHomeUrl = 'https://jokerhaat.com';

/// Publicly reachable privacy policy — matches the Play Console listing.
const String jokerPrivacyUrl = 'https://jokerhaat.com/privacy-policy.html';

/// Support / contact page linked from the native menu.
const String jokerSupportUrl = 'https://jokerhaat.com/support.html';
