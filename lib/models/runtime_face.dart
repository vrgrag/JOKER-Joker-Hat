// ============================================================
// RUNTIME FACE — which experience the install committed to
// ============================================================
// Persisted to shared preferences so returning launches route to
// the same experience the install first saw. See the state-machine
// section of the gray-flow guide for the transition rules.
// ============================================================

/// Which experience this install committed to.
///
/// - [portal]   — user previously routed to the WebView (gray path).
/// - [carnival] — user previously routed to the native game (white path).
/// - [pending]  — first launch, verdict not yet issued.
enum RuntimeFace {
  portal('portal'),
  carnival('carnival'),
  pending('pending');

  const RuntimeFace(this.tag);

  final String tag;

  static RuntimeFace decode(String? raw) {
    for (final RuntimeFace f in RuntimeFace.values) {
      if (f.tag == raw) return f;
    }
    return RuntimeFace.pending;
  }

  String encode() => tag;
}
