import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../bridge/insight.dart';
import '../core/app_colors.dart';
import '../gate/beacon_hub.dart';
import '../gate/link_pulse.dart';
import '../gate/ua_forge.dart';
import '../gate/vault_store.dart';
import 'offline_masque.dart';

// ============================================================
// PORTAL MASQUE — immersive full-screen WebView (gray content)
// ============================================================
// Hosts the destination URL with all the invariants that keep the
// shell indistinguishable from a real Chrome tab:
//   • Real-device forged User-Agent (from `forgedHttp.agent`)
//   • Both orientations, immersive system UI hidden
//   • Camera cutout preserved in landscape (SafeArea top/sides only)
//   • Redirect-loop recovery (3 attempts) + fast offline swap
//   • Live connectivity watcher with 700ms debounce
//   • Warm push URL injection via [BeaconHub.onNavigate]
//   • Native chooser file upload via MethodChannel bound to
//     [MainActivity.kt] (no file_picker plugin — see pitfalls §1)
//   • Third-party cookies, media autoplay, DRM permission grant
//   • JS shim that neutralises site safe-area insets + scrolls
//     focused inputs above the keyboard (visualViewport based)
// ============================================================

class PortalMasque extends StatefulWidget {
  const PortalMasque({
    super.key,
    required this.destination,
    required this.vault,
    required this.beacon,
    required this.linkPulse,
  });

  final String destination;
  final VaultStore vault;
  final BeaconHub beacon;
  final LinkPulse linkPulse;

  @override
  State<PortalMasque> createState() => _PortalMasqueState();
}

class _PortalMasqueState extends State<PortalMasque>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _spinner = true;
  bool _bouncedOffline = false;
  String? _lastMainFrame;
  int _redirectRetries = 0;
  Timer? _offlineDebounce;
  StreamSubscription<List<ConnectivityResult>>? _adapterSub;

  // Clarity funnel state. `_offerReached` flips on the first
  // successful main-frame `onPageFinished`; `_pageHadError` resets
  // per-navigation so a mid-load error never counts as a success.
  bool _offerReached = false;
  bool _pageHadError = false;

  // Fingerprint-safe channel name — MUST stay in sync with the value
  // set in `MainActivity.kt` (private val channelName).
  static const MethodChannel _uploadChannel =
      MethodChannel('jhat/portal_upload');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _enterImmersive();
    Insight.screen('web');
    Insight.event('web_open');
    _createController();

    widget.beacon.onNavigate = (String url) {
      if (mounted) _web.loadRequest(Uri.parse(url));
    };

    _adapterSub =
        widget.linkPulse.adapters.listen((List<ConnectivityResult> states) {
      final bool allDown = states.isNotEmpty &&
          states.every(
            (ConnectivityResult s) => s == ConnectivityResult.none,
          );
      if (!allDown) {
        _offlineDebounce?.cancel();
        return;
      }
      _offlineDebounce?.cancel();
      _offlineDebounce =
          Timer(const Duration(milliseconds: 700), _swapToOffline);
    });
  }

  void _enterImmersive() {
    // Full immersive: both status + nav bars are hidden so no system
    // "HUD" appears over content in either orientation. Keyboard is
    // handled by the JS scroll fix (visualViewport-based) so we do
    // NOT need the physical window to resize.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _enterImmersive();
      Insight.event('web_foreground');
    } else if (state == AppLifecycleState.paused) {
      // Paused while `last_screen == web` is the clearest drop-off
      // signal we have — combine with the last_screen tag to filter.
      Insight.event('web_background');
    }
  }

  void _createController() {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(forgedHttp.agent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..addJavaScriptChannel(
        'AegisInsight',
        onMessageReceived: (JavaScriptMessage m) => _onWebSignal(m.message),
      )
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          _pageHadError = false;
          if (mounted) setState(() => _spinner = true);
        },
        onPageFinished: (String url) {
          if (mounted) setState(() => _spinner = false);
          _redirectRetries = 0;
          _neutraliseSiteSafeArea();
          _installKeyboardScroll();
          // Idempotent — the probe guards itself with a window flag.
          _installInsightProbe();
          _trackWebPage(url);
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;
          _pageHadError = true;

          final String d = err.description.toLowerCase();
          final String reason = _classifyWebError(err);
          final String failed = _lastMainFrame ?? widget.destination;
          final String host = Uri.tryParse(failed)?.host ?? '';
          Insight.event('web_error');
          Insight.tag('web_error_reason', reason);
          Insight.tag(
              'web_last_error', '${err.errorCode}:${err.description}');
          if (host.isNotEmpty) Insight.tag('web_error_host', host);
          if (!_offerReached) {
            Insight.event('web_offer_unreachable');
            Insight.tag('offer_reached', 'false');
            Insight.tag('offer_unreachable_reason', reason);
          } else {
            Insight.event('web_error_after_load');
          }

          final bool loop = reason == 'redirect_loop' ||
              err.errorCode == -1007 ||
              err.errorCode == -9;
          if (loop && _lastMainFrame != null && _redirectRetries < 3) {
            _redirectRetries++;
            _web.loadRequest(Uri.parse(_lastMainFrame!));
            return;
          }

          // Cover the WebView's native error page immediately.
          if (mounted) setState(() => _spinner = true);

          final bool dnsFail = d.contains('name_not_resolved') ||
              d.contains('err_name_not_resolved') ||
              d.contains('internet_disconnected') ||
              d.contains('network_changed') ||
              err.errorCode == -105 ||
              err.errorCode == -106 ||
              err.errorCode == -21;
          if (dnsFail) {
            _swapToOffline();
          } else {
            _probeThenGoOffline();
          }
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> inShell = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (inShell.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMainFrame = req.url;
            return NavigationDecision.navigate;
          }
          // External scheme = payment / deposit / auth hand-off. Tag
          // the scheme so the dashboard can slice deposit intents by
          // whichever app the site punted them to.
          Insight.event('web_external');
          Insight.tag('web_external_scheme', uri.scheme);
          _handoffExternal(uri);
          return NavigationDecision.prevent;
        },
      ));

    _tuneAndroid();
    _web.loadRequest(Uri.parse(widget.destination));
  }

  // ─────────────────────────────────────────────────────────
  // Clarity funnel — page tracking, error classifier, JS probe
  // ─────────────────────────────────────────────────────────

  void _trackWebPage(String url) {
    final Uri? uri = Uri.tryParse(url);
    Insight.screenName(
        'web:${uri == null ? url : '${uri.host}${uri.path}'}');
    Insight.event('web_page');
    Insight.tag('web_last_url', url);
    if (!_offerReached && !_pageHadError) {
      _offerReached = true;
      Insight.event('web_offer_reached');
      Insight.tag('offer_reached', 'true');
      if (uri?.host != null) Insight.tag('offer_host', uri!.host);
    }
    if (_depositRx.hasMatch(url)) {
      Insight.event('web_cashier_page');
      Insight.tag('reached_cashier', 'true');
    }
    _trackAuthPage(url);
  }

  void _trackAuthPage(String url) {
    if (_registerRx.hasMatch(url)) {
      Insight.event('web_register_page');
      Insight.tag('reached_register', 'true');
    } else if (_loginRx.hasMatch(url)) {
      Insight.event('web_login_page');
      Insight.tag('reached_login', 'true');
    }
  }

  static String _classifyWebError(WebResourceError err) {
    final String d = err.description.toLowerCase();
    final int c = err.errorCode;
    if (d.contains('connection_refused') ||
        d.contains('connection refused')) {
      return 'connection_refused';
    }
    if (d.contains('too_many_redirects') ||
        d.contains('too many redirects')) {
      return 'redirect_loop';
    }
    if (d.contains('name_not_resolved') ||
        d.contains('address_unreachable') ||
        d.contains('unknownhost') ||
        c == -2) {
      return 'dns_unresolved';
    }
    if (d.contains('timed out') || d.contains('timeout') || c == -8) {
      return 'timeout';
    }
    if (d.contains('internet_disconnected') ||
        d.contains('network_changed') ||
        c == -6) {
      return 'no_network';
    }
    if (d.contains('connection_reset')) return 'connection_reset';
    if (d.contains('connection_closed') || d.contains('empty_response')) {
      return 'connection_closed';
    }
    if (d.contains('ssl') || d.contains('cert') || c == -11) {
      return 'ssl_error';
    }
    if (d.contains('blocked')) return 'blocked';
    return 'other';
  }

  static final RegExp _depositRx = RegExp(
    r'(deposit|cashier|top.?up|replenish|payment|checkout|wallet|пополн|депозит|касс|оплат|внести|платеж)',
    caseSensitive: false,
  );
  static final RegExp _registerRx = RegExp(
    r'(sign.?up|regist|create.?account|onboarding|регистрац|зарегистр)',
    caseSensitive: false,
  );
  static final RegExp _loginRx = RegExp(
    r'(sign.?in|log.?in|log.?on|/auth\b|authoriz|войти|вход|авториз)',
    caseSensitive: false,
  );

  /// In-page probe: reports SPA route changes and deposit / auth
  /// clicks + submits over the [AegisInsight] JavaScript channel.
  /// Guarded by `window.__aegisInsight` so re-injection on every
  /// `onPageFinished` is a no-op.
  void _installInsightProbe() {
    _web.runJavaScript(r'''
(function(){
  if (window.__aegisInsight) return; window.__aegisInsight = true;
  function send(t){ try { AegisInsight.postMessage(t); } catch(e){} }
  var DEP=/(deposit|cashier|top.?up|add funds|replenish|payment|pay now|checkout|withdraw|пополн|депозит|касс|оплат|внести|вывод|платеж)/i;
  var REG=/(sign.?up|regist|create.?account|регистрац|зарегистр)/i;
  var LOG=/(sign.?in|log.?in|log.?on|войти|вход|авториз)/i;
  var lastPath='';
  function reportPath(){ var p=location.pathname+location.search; if(p!==lastPath){ lastPath=p; send('path:'+p);} }
  reportPath();
  ['pushState','replaceState'].forEach(function(fn){ var o=history[fn]; history[fn]=function(){ var r=o.apply(this,arguments); setTimeout(reportPath,60); return r; }; });
  window.addEventListener('popstate',function(){ setTimeout(reportPath,60); });
  document.addEventListener('click',function(e){
    try{ var el=e.target;
      for(var i=0;i<4&&el;i++){
        var t=((el.innerText||el.value||(el.getAttribute&&el.getAttribute('aria-label'))||'')+'').trim();
        if(t){ if(DEP.test(t)){send('deposit_click:'+t.slice(0,60));return;}
               if(REG.test(t)){send('register_click:'+t.slice(0,60));return;}
               if(LOG.test(t)){send('login_click:'+t.slice(0,60));return;} }
        el=el.parentElement;
      }
    }catch(x){}
  },true);
  document.addEventListener('submit',function(e){
    try{ var f=e.target;
      var pw=f.querySelectorAll?f.querySelectorAll('input[type="password"]'):[];
      var blob=((f.innerText||'')+' '+(f.getAttribute('action')||'')+' '+(f.className||''));
      var confirm=f.querySelector&&(f.querySelector('input[name*="confirm" i]')||f.querySelector('input[name*="repeat" i]'));
      if(pw&&pw.length>=2){send('auth_submit:register');return;}
      if(pw&&pw.length===1){ send('auth_submit:'+((confirm||REG.test(blob))?'register':'login')); return; }
      if(REG.test(blob)){send('auth_submit:register');return;}
      if(LOG.test(blob)){send('auth_submit:login');return;}
      send('form_submit');
    }catch(x){ send('form_submit'); }
  },true);
})();
''');
  }

  void _onWebSignal(String raw) {
    final int i = raw.indexOf(':');
    final String type = i < 0 ? raw : raw.substring(0, i);
    final String data = i < 0 ? '' : raw.substring(i + 1);
    switch (type) {
      case 'path':
        Insight.event('web_spa_route');
        Insight.tag('web_last_path', data);
        if (_depositRx.hasMatch(data)) {
          Insight.event('web_cashier_page');
          Insight.tag('reached_cashier', 'true');
        }
        _trackAuthPage(data);
        break;
      case 'deposit_click':
        Insight.event('web_deposit_click');
        Insight.tag('deposit_intent', 'true');
        if (data.isNotEmpty) Insight.tag('deposit_label', data);
        break;
      case 'register_click':
        Insight.event('web_register_click');
        Insight.tag('register_intent', 'true');
        break;
      case 'login_click':
        Insight.event('web_login_click');
        Insight.tag('login_intent', 'true');
        break;
      case 'auth_submit':
        if (data == 'register') {
          Insight.event('web_register_submit');
          Insight.tag('attempted_register', 'true');
        } else {
          Insight.event('web_login_submit');
          Insight.tag('attempted_login', 'true');
        }
        break;
      case 'form_submit':
        Insight.event('web_form_submit');
        break;
    }
  }

  void _tuneAndroid() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
    final AndroidWebViewController android =
        _web.platform as AndroidWebViewController;

    // Inline autoplay video (no tap-to-start, no full-screen takeover).
    android.setMediaPlaybackRequiresUserGesture(false);

    // Auto-grant Protected Media / MIDI-sysex so DRM streams play
    // without a modal permission prompt. Camera + mic requests
    // are also granted — the sites we host only use them behind an
    // explicit user gesture (matching Chrome's default behaviour).
    android.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest req) => req.grant(),
    );

    // Site file uploads bridge to the Android chooser via the
    // MethodChannel bound in MainActivity.kt — no file_picker
    // plugin needed (pitfalls §1).
    android.setOnShowFileSelector(_pickFiles);

    // Third-party cookies keep OAuth / payment provider sessions
    // alive across the redirect chain.
    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(android, true);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final List<Object?>? picked = await _uploadChannel
          .invokeMethod<List<Object?>>('pick', <String, Object>{
        'multiple': params.mode == FileSelectorMode.openMultiple,
        'mimeTypes': params.acceptTypes
            .where((String t) => t.trim().isNotEmpty)
            .toList(),
      });
      if (picked == null) return const <String>[];
      return picked.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _handoffExternal(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  // Probe-then-show: WebView load errors can be transient (server
  // 502s, race conditions during redirects). We only swap to offline
  // after a real DNS-level failure confirmation.
  Future<void> _probeThenGoOffline() async {
    if (_bouncedOffline) return;
    final bool online = await widget.linkPulse.hasReach();
    if (online) return;
    _swapToOffline();
  }

  void _swapToOffline() {
    if (_bouncedOffline || !mounted) return;
    _bouncedOffline = true;
    final String rebuildTarget = _lastMainFrame ?? widget.destination;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflineMasque(
          rebuildOnRetry: (_) => PortalMasque(
            destination: rebuildTarget,
            vault: widget.vault,
            beacon: widget.beacon,
            linkPulse: widget.linkPulse,
          ),
        ),
      ),
    );
  }

  // ---- JS injections ----

  /// Scrolls focused inputs above the keyboard using visualViewport +
  /// a single delayed pass (behavior:'auto'). NEVER 'smooth' — that
  /// races the keyboard animator and produces the jitter documented
  /// in android_gray_guide.md §"Keyboard visibly jumps".
  void _installKeyboardScroll() {
    _web.runJavaScript(r'''
(function(){
  if(window.__jhKb) return; window.__jhKb=true;
  function isField(el){return el&&(el.tagName==='INPUT'||el.tagName==='TEXTAREA'||el.isContentEditable);}
  function bring(){
    var el=document.activeElement; if(!isField(el))return;
    var vp=window.visualViewport;
    if(vp){
      var r=el.getBoundingClientRect(); var bottom=vp.offsetTop+vp.height;
      if(r.bottom>bottom-20||r.top<vp.offsetTop){el.scrollIntoView({behavior:'auto',block:'nearest'});}
    } else { el.scrollIntoView({behavior:'auto',block:'nearest'}); }
  }
  document.addEventListener('focusin',function(e){ if(isField(e.target)) setTimeout(bring,350); });
  if(window.visualViewport){
    var prev=window.visualViewport.height;
    window.visualViewport.addEventListener('resize',function(){
      var h=window.visualViewport.height; if(h<prev) setTimeout(bring,120); prev=h;
    });
  }
})();
''');
  }

  /// Neutralises site-defined safe-area CSS variables so notched
  /// Android devices never show white bands, WITHOUT killing the
  /// partner site's own horizontal gutters. See
  /// .cursor/rules/webview_safe_area_injection.mdc — do not add
  /// `padding-left`/`right` overrides on html/body/#app/#root here.
  void _neutraliseSiteSafeArea() {
    _web.runJavaScript(r'''
(function(){
  if(window.__jhSa) return; window.__jhSa=true;
  var ID='__jh_sa';
  var CSS=':root{--safe-area-inset-top:0px!important;--safe-area-inset-right:0px!important;'
    +'--safe-area-inset-bottom:0px!important;--safe-area-inset-left:0px!important;'
    +'--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;'
    +'--safe-top:0px!important;--safe-bottom:0px!important;'
    +'--safe-left:0px!important;--safe-right:0px!important;}'
    +'.gameview-mobile-header,.app-header,.js-safe-top{padding-top:0!important;margin-top:0!important;}';
  function kbOpen(){ if(!window.visualViewport)return false; return window.visualViewport.height<window.innerHeight*0.75; }
  function apply(){
    if(kbOpen())return;
    var head=document.head||document.documentElement; if(!head)return;
    var m=document.querySelector('meta[name="viewport"]');
    if(m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content')||'')){
      var c=(m.getAttribute('content')||'').replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      m.setAttribute('content', c+(c?', ':'')+'viewport-fit=contain');
    }
    var s=document.getElementById(ID);
    if(!s){ s=document.createElement('style'); s.id=ID; head.appendChild(s); }
    if(s.textContent!==CSS) s.textContent=CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var o=history[fn]; history[fn]=function(){var r=o.apply(this,arguments); setTimeout(apply,80); setTimeout(apply,400); return r;};
  });
  window.addEventListener('popstate',function(){setTimeout(apply,80);});
  setInterval(apply,2500);
})();
''');
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
    // Back on the first page intentionally does nothing — never
    // close the WebView (TZ §Back navigation).
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _offlineDebounce?.cancel();
    _adapterSub?.cancel();
    widget.beacon.onNavigate = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _back();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        // Manifest already sets adjustResize — Flutter must NOT ALSO
        // resize or the WebView receives two resize signals and
        // content jumps (pitfalls in android_gray_guide.md §10).
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // SafeArea handles the notch / cutout on TOP and SIDES
            // in both orientations; bottom is intentionally 0 so the
            // WebView reaches the gesture bar and the keyboard is
            // free to overlay it (JS handles scroll).
            SafeArea(
              bottom: false,
              child: WebViewWidget(controller: _web),
            ),
            if (_spinner && !landscape)
              const ColoredBox(
                color: Color(0x80000000),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.goldBright,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
