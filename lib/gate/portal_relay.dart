import 'dart:convert';

import '../config/appspec.dart';
import '../models/portal_reply.dart';
import 'ua_forge.dart';
import 'vault_store.dart';

// ============================================================
// PORTAL RELAY — posts the attribution body, reads the verdict
// ============================================================
// Sends the flat attribution+device body to the portal endpoint. A
// successful `{ok:true, url, expires}` gets cached in the vault so
// returning launches with a valid TTL can skip the network call. Any
// error path returns `PortalReply.dead(…)` — the router then decides
// whether to fall back to a cached URL or route into the native game.
//
// TZ hard invariant (see .cursor/rules/android_gray_guide.md §"Config
// Request Contract" §9):
//   • Only a SUCCESSFUL {ok:false} response commits the install to
//     `RuntimeFace.carnival` (native forever). Network errors leave
//     the face as `pending`, so a Wi-Fi retry can still succeed.
// ============================================================

class PortalRelay {
  PortalRelay(this._vault);

  final VaultStore _vault;

  Future<PortalReply> query(Map<String, dynamic> body) async {
    final String endpoint = AppSpec.portalEndpoint;
    if (endpoint.isEmpty) {
      return PortalReply.dead('no-endpoint');
    }

    try {
      final dynamic response = await forgedHttp
          .post(
            Uri.parse(endpoint),
            headers: const <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(Duration(seconds: AppSpec.portalTimeoutSeconds));

      if (response.statusCode != 200) {
        return PortalReply.dead('http-${response.statusCode}');
      }

      final Map<String, dynamic> map =
          jsonDecode(response.body) as Map<String, dynamic>;
      final PortalReply reply = PortalReply.fromMap(map);

      if (reply.granted && reply.hasDestination) {
        await _vault.writeCachedDestination(reply.destination!);
        if (reply.expiresAtEpoch != null) {
          await _vault.writeDestExpiry(reply.expiresAtEpoch!);
        }
      }
      return reply;
    } catch (e) {
      return PortalReply.dead(e.toString());
    }
  }

  Future<String?> cachedDestination() => _vault.readCachedDestination();
}
