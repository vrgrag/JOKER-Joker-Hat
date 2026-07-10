// ignore_for_file: avoid_print
// Run with:  dart run tool/pack_stashed.dart
//
// Emits the six encoded byte arrays that back `lib/cipher/stashed_bytes.dart`.
// After editing any of the plaintext values below (or the salt phrase / tape
// length in `lib/cipher/masked_bytes.dart`), rerun this tool and paste the
// output into stashed_bytes.dart. Never commit the plaintext table — this
// file is a workbench, not a shipped artefact.

import 'package:joker_hat/cipher/masked_bytes.dart';

const String _configEndpoint = 'https://jokerhaat.com/config.php';
const String _gcdBase = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';

// Bump the browser fragment on every project — see
// .cursor/rules/gray_user_agent.mdc for the rule.
// Chrome major must stay 149, build/patch must be freshly generated.
const String _chromeVersion = '149.0.7735.189';
const String _webkitVersion = '537.36';

// AppsFlyer dev key issued for the Joker Hat OneLink account.
const String _attributionKey = 'iMoDmSp9JgQtutGzvfVhFk';

// Firebase project_id from android/app/google-services.json →
// project_info.project_id. Sent inside the portal body so the
// backend can validate the FCM push channel is theirs.
const String _messagingProject = 'joker-hat-29d5c';

void main() {
  _dump('_configEndpointBytes', _configEndpoint);
  _dump('_gcdBaseBytes', _gcdBase);
  _dump('_chromeVersionBytes', _chromeVersion);
  _dump('_webkitVersionBytes', _webkitVersion);
  _dump('_attributionKeyBytes', _attributionKey);
  _dump('_messagingProjectBytes', _messagingProject);
}

void _dump(String name, String value) {
  if (value.isEmpty) {
    print('const List<int> $name = <int>[];');
    return;
  }
  final packed = conceal(value);
  final joined = packed.join(', ');
  print('const List<int> $name = <int>[$joined];');
}
