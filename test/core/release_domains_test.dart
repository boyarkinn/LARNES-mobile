import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larnes_mobile/core/navigation/public_site.dart';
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
        contains('android:host="$host"'),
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

  test('manifest and Dart route exactly the same invitations and polls', () {
    final xml = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final section = xml
        .split('<!-- domains:begin -->')
        .last
        .split('<!-- domains:end -->')
        .first;
    final paths = RegExp(
      'android:path="([^"]+)"',
    ).allMatches(section).map((m) => m[1]!).toSet();
    expect(section, isNot(contains('pathPrefix')));
    expect(paths.length, (ReleaseDomains.inviteKinds.length + 1) * 4);
    for (final host in ReleaseDomains.linkHosts) {
      for (final path in paths) {
        final uri = Uri.parse(
          'https://$host$path?token=a%2Bb&site=bad.test#poll=value',
        );
        if (path.endsWith('/availability')) {
          expect(
            Uri.parse(mapAvailabilityUriToAppPath(uri)!).fragment,
            'poll=value',
          );
        } else {
          final name = uri.pathSegments.last;
          final target = name == 'preaccount-claim'
              ? 'family-adult-claim'
              : name;
          expect(mapInviteUriToAppPath(uri), '/invite/$target?token=a%2Bb');
        }
      }
      for (final path in [
        '/invite/family',
        '/invite/preaccount',
        '/invite/network-family',
        '/invite/center-teacher',
        '/invite/center-family',
        '/invite/lesson/room',
        '/invite/lesson/left',
        '/join-lesson',
        '/invited',
        '/invite//lesson',
        '/availability/other',
        '/boards',
        '/homework',
      ]) {
        for (final locale in ['', '/ru', '/en', '/ar']) {
          final uri = Uri.https(host, '$locale$path');
          expect(paths, isNot(contains(uri.path)));
          expect(
            mapInviteUriToAppPath(uri) ?? mapAvailabilityUriToAppPath(uri),
            isNull,
          );
        }
      }
    }
  });

  test(
    'public website follows deployment without moving the API or sending credentials',
    () async {
      final api = AppConfig.apiBaseUrl;
      final client = Dio();
      addTearDown(() => client.close(force: true));
      Object? origin;
      var status = 200;
      client.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            expect(options.uri.toString(), '$api/api/public-origin');
            expect(options.followRedirects, isFalse);
            expect(options.headers.containsKey('Authorization'), isFalse);
            expect(options.headers.containsKey('Cookie'), isFalse);
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: status,
                data: {'origin': origin},
              ),
            );
          },
        ),
      );
      for (final host in ReleaseDomains.pollHosts) {
        origin = 'https://$host';
        final base = await currentPublicSite(client: client);
        expect(buildLegalHubUrl(locale: 'en', base: base), '$origin/en/legal');
        expect(
          buildAppWebUrl('/ru/legal?version=1', base: base),
          '$origin/ru/legal?version=1',
        );
        expect(AppConfig.apiBaseUrl, api);
      }
      final host = ReleaseDomains.pollHosts.last;
      for (final bad in [
        'https://other.test',
        'https://user@$host',
        'http://$host',
        'https://$host/path',
        null,
        {},
      ]) {
        origin = bad;
        expect(
          await currentPublicSite(client: client),
          AppConfig.publicBaseUrl,
        );
      }
      origin = 'https://$host';
      status = 302;
      expect(await currentPublicSite(client: client), AppConfig.publicBaseUrl);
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
