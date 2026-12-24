import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:magic/magic.dart';
import 'package:magic_social_auth/src/exceptions/social_auth_exception.dart';
import 'package:magic_social_auth/src/flow/pkce.dart';
import 'package:magic_social_auth/src/flow/social_flow.dart';
import 'package:magic_social_auth/src/flow/web_flow_slot.dart';
import 'package:magic_social_auth/src/models/social_auth_result.dart';
import 'package:magic_social_auth/src/models/social_platform.dart';

class _User extends Model with Authenticatable {
  @override
  String get table => 'users';

  @override
  String get resource => 'users';
}

/// One request as the socket saw it.
typedef _Seen = ({String path, String? authorization, Map body});

/// A loopback backend answering the social routes.
///
/// `Http.fake()` never runs an interceptor and never encodes a body, so what
/// the server actually receives (the JSON on the wire, the bearer the
/// `AuthInterceptor` attaches) is only observable on a real socket.
///
/// This file deliberately never calls `TestWidgetsFlutterBinding
/// .ensureInitialized()`: the test binding installs an `HttpOverrides` whose
/// client answers every request 400, and nothing here needs the binding.
class _Backend {
  _Backend._(this._server) {
    _server.listen(_answer);
  }

  final HttpServer _server;

  final List<_Seen> seen = [];

  /// Paths answering 401, as the backend refuses a bad provider token.
  final Set<String> refused = {};

  static Future<_Backend> start() async =>
      _Backend._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  String get baseUrl => 'http://127.0.0.1:${_server.port}/api/v1';

  Future<void> _answer(HttpRequest request) async {
    final String raw = await utf8.decoder.bind(request).join();
    seen.add((
      path: request.uri.path,
      authorization: request.headers.value('authorization'),
      body: raw.isEmpty ? {} : jsonDecode(raw) as Map,
    ));

    final Object answer = switch (request.uri.path) {
      '/api/v1/user/social-accounts/link-ticket' => {
        'data': {'ticket': 't1ck3t'},
      },
      '/api/v1/auth/social/exchange' => {
        'data': {
          'user': {'id': 1},
          'token': '1|issued',
        },
      },
      _ => {'message': 'Not Found'},
    };

    final bool isRefused = refused.contains(request.uri.path);

    request.response
      ..statusCode = isRefused ? 401 : 200
      ..headers.contentType = ContentType.json
      ..write(
        jsonEncode(
          isRefused
              ? {'message': 'Refused.', 'code': 'invalid_identity'}
              : answer,
        ),
      );
    await request.response.close();
  }

  Future<void> close() => _server.close(force: true);
}

/// The browser stood in for: it lands on the App Link with a fixed code and
/// remembers the redirect it was sent to.
class _LoopbackFlow extends SocialFlow {
  _LoopbackFlow()
    : super(platform: SocialPlatform.android, slot: WebFlowSlot());

  final List<Uri> browsed = [];

  @override
  Future<String> authenticate({
    required String url,
    required String callbackUrlScheme,
    required FlutterWebAuth2Options options,
  }) async {
    browsed.add(Uri.parse(url));

    return 'https://app.example.com/auth/social?code=Zk3';
  }
}

void main() {
  late _Backend backend;

  setUp(() async {
    MagicApp.reset();
    Magic.flush();
    Log.fake();
    Vault.fake();
    backend = await _Backend.start();
    Config.set('network.drivers.api', {
      'base_url': backend.baseUrl,
      'headers': {'Accept': 'application/json'},
    });
    Config.set('social_auth.callback', {
      'android': 'https://app.example.com/auth/social',
    });

    // The real stack: the driver the NetworkServiceProvider builds from config,
    // with the AuthInterceptor the AuthServiceProvider adds to it.
    NetworkServiceProvider(MagicApp.instance).register();
    Magic.singleton('auth', AuthManager.new);
    Auth.manager.forgetGuards();
    Magic.make<NetworkDriver>('network').addInterceptor(AuthInterceptor());
  });

  tearDown(() async {
    await backend.close();
    Auth.manager.forgetGuards();
    Vault.unfake();
    Log.unfake();
    MagicApp.reset();
    Magic.flush();
  });

  Future<void> signInAsGuest() async {
    final BaseGuard guard = Auth.guard() as BaseGuard;
    await guard.storeToken('guest-token');
    guard.setUser(_User()..setRawAttributes({'id': 7}, sync: true));
  }

  Future<void> expectRefusedSignInKeepsGuest(
    Future<SocialAuthResult> Function() attempt,
    String path,
  ) async {
    await signInAsGuest();
    backend.refused.add(path);

    await expectLater(
      attempt(),
      throwsA(
        isA<SocialAuthException>().having(
          (e) => e.statusCode,
          'statusCode',
          401,
        ),
      ),
    );

    expect(Auth.check(), isTrue);
    expect(await Auth.getToken(), 'guest-token');
    expect(backend.seen.single.path, path);
    expect(backend.seen.single.authorization, isNull);
  }

  test('a refused provider token keeps the guest signed in', () async {
    await expectRefusedSignInKeepsGuest(
      () => _LoopbackFlow().token('google', idToken: 'bad'),
      '/api/v1/auth/social/google/token',
    );
  });

  test(
    'a refused browser sign-in exchange keeps the guest signed in',
    () async {
      await expectRefusedSignInKeepsGuest(
        () => _LoopbackFlow().signIn('github'),
        '/api/v1/auth/social/exchange',
      );
    },
  );

  test('a native connect and confirm send the bearer', () async {
    await signInAsGuest();
    final _LoopbackFlow flow = _LoopbackFlow();

    await flow.token('google', idToken: 'x', intent: SocialIntent.connect);
    await flow.token('google', idToken: 'x', intent: SocialIntent.confirm);

    expect(backend.seen.map((s) => s.authorization), [
      'Bearer guest-token',
      'Bearer guest-token',
    ]);
  });

  test('a browser confirm sends the bearer on the exchange', () async {
    await signInAsGuest();

    await _LoopbackFlow().confirm('github');

    expect(backend.seen.single.path, '/api/v1/auth/social/exchange');
    expect(backend.seen.single.authorization, 'Bearer guest-token');
  });

  test('a sign-in exchanges {code, code_verifier} for the session', () async {
    final _LoopbackFlow flow = _LoopbackFlow();

    final SocialAuthResult result = await flow.signIn('github');

    final _Seen exchange = backend.seen.single;
    expect(exchange.path, '/api/v1/auth/social/exchange');
    expect(exchange.body.keys, ['code', 'code_verifier']);
    expect(exchange.body['code'], 'Zk3');
    expect(
      Pkce.challengeFor(exchange.body['code_verifier'] as String),
      flow.browsed.single.queryParameters['challenge'],
    );
    expect(exchange.authorization, isNull);
    expect(result.token, '1|issued');
  });

  test(
    'a connect sends the bearer on link-ticket and on the exchange',
    () async {
      final BaseGuard guard = Auth.guard() as BaseGuard;
      await guard.storeToken('signed-in-token');
      guard.setUser(_User()..setRawAttributes({'id': 1}, sync: true));
      final _LoopbackFlow flow = _LoopbackFlow();

      await flow.connect('github', {'password': 'CurrentSecret123'});

      final [_Seen ticket, _Seen exchange] = backend.seen;
      expect(ticket.path, '/api/v1/user/social-accounts/link-ticket');
      expect(ticket.authorization, 'Bearer signed-in-token');
      expect(ticket.body['provider'], 'github');
      expect(ticket.body['password'], 'CurrentSecret123');
      expect(
        flow.browsed.single.toString(),
        startsWith('${backend.baseUrl}/auth/social/github/redirect?'),
      );
      expect(
        flow.browsed.single.queryParameters['challenge'],
        ticket.body['challenge'],
      );
      expect(flow.browsed.single.queryParameters['ticket'], 't1ck3t');
      expect(exchange.authorization, 'Bearer signed-in-token');
      expect(
        Pkce.challengeFor(exchange.body['code_verifier'] as String),
        ticket.body['challenge'],
      );
    },
  );
}
