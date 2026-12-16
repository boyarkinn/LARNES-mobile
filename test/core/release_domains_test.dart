import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/core/config/app_config.dart';
import 'package:larnes_mobile/core/config/release_domains.dart';
import 'package:larnes_mobile/core/deep_links/availability_link.dart';
import 'package:larnes_mobile/core/deep_links/invite_deep_link.dart';
import 'package:larnes_mobile/core/navigation/legal_web_url.dart';
import 'package:larnes_mobile/trainers/audio/catalog_audio_store.dart';

void main() {
  test('Flutter, Android, iOS, and embedded board share release inputs', () {
    final record = jsonDecode(
      File('assets/call/domains.json').readAsStringSync(),
    );
    expect(record['revision'], ReleaseDomains.revision);
    expect(record['publicSite'], ReleaseDomains.publicSite);
    expect(record['mobileApi'], AppConfig.prodApiBaseUrl);
    expect(record['linkHosts'], ReleaseDomains.linkHosts);
    expect(record['audio'], catalogAudioPublicBase);
    final file = File('assets/call/larnes-board.js').openSync();
    try {
      expect(
        utf8.decode(file.readSync(88), allowMalformed: true),
        startsWith('// domains-sha256=${ReleaseDomains.revision}'),
      );
    } finally {
      file.closeSync();
    }
    for (final host in ReleaseDomains.linkHosts) {
      expect(
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
        contains('android:host="$host" android:pathPrefix="/ar/invite"'),
      );
      expect(
        File('ios/Runner/Runner.entitlements').readAsStringSync(),
        contains('applinks:$host<'),
      );
      expect(
        mapInviteUriToAppPath(
          Uri.parse('https://$host/ar/invite/lesson?token=ok'),
        ),
        '/invite/lesson?token=ok',
      );
    }
  });

  test(
    'public links never inherit the API override or an untrusted poll host',
    () {
      expect(
        buildAppWebUrl('/ru/legal'),
        '${AppConfig.publicBaseUrl}/ru/legal',
      );
      expect(
        mapInviteUriToAppPath(
          Uri.parse('https://foreign.example/ru/invite/lesson?token=ok'),
        ),
        isNull,
      );
      final fallback = AppConfig.publicBaseUrl;
      expect(
        availabilityOrigin(
          Uri.parse('/availability?site=foreign.example'),
          fallback,
        ).origin,
        Uri.parse(fallback).origin,
      );
      for (final host in ReleaseDomains.pollHosts) {
        final path = mapAvailabilityUriToAppPath(
          Uri.parse('https://$host/en/availability#poll=abc'),
        )!;
        expect(
          availabilityOrigin(
            Uri.parse(path),
            'https://fallback.example',
          ).origin,
          'https://$host',
        );
        expect(Uri.parse(path).fragment, 'poll=abc');
      }
    },
  );

  test('catalog requires an exact release origin, path and digest', () {
    final sha = 'a' * 64;
    final url = '$catalogAudioPublicBase/v1/$sha.mp3';
    expect(isCatalogClipUrl(url, sha), isTrue);
    expect(isCatalogClipUrl('$url?x=1', sha), isFalse);
    expect(
      isCatalogClipUrl('https://foreign.example/v1/$sha.mp3', sha),
      isFalse,
    );
    expect(isCatalogClipUrl(url, 'b' * 64), isFalse);
  });
}
