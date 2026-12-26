import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:magic/magic.dart';
import 'package:magic_social_auth/src/contracts/social_driver.dart';
import 'package:magic_social_auth/src/contracts/social_sign_in_extra.dart';
import 'package:magic_social_auth/src/drivers/google_driver.dart';
import 'package:magic_social_auth/src/exceptions/social_auth_exception.dart';
import 'package:magic_social_auth/src/models/social_auth_result.dart';
import 'package:magic_social_auth/src/models/social_platform.dart';

void main() {
  late FakeNetworkDriver http;
  late FakeLogManager log;

  setUp(() {
    MagicApp.reset();
    log = Log.fake();
    GoogleDriver.resetInitialization();
    _FakeGoogleDriver.initializations.clear();
    http = Http.fake({
      '/auth/social/google/token': Http.response({
        'data': {
          'user': {'id': 1},
          'token': '1|abc',
        },
      }),
    });
  });

  tearDown(MagicApp.reset);

  List<MagicRequest> sent() => [
    for (final (MagicRequest request, _) in http.recorded) request,
  ];

  test('runs natively on iOS and Android only', () {
    final GoogleDriver driver = GoogleDriver(const {});

    expect(driver.name, 'google');
    expect(driver.supportedPlatforms, {
      SocialPlatform.ios,
      SocialPlatform.android,
    });
  });

  group('signIn', () {
    test('posts the ID token with intent signin and no nonce', () async {
      final _FakeGoogleDriver driver = _FakeGoogleDriver();

      final SocialAuthResult result = await driver.signIn();

      final MagicRequest request = sent().single;
      expect(request.method, 'POST');
      expect(request.url, '/auth/social/google/token');
      expect(request.data, {'id_token': 'google-id-token', 'intent': 'signin'});
      expect((request.data as Map).containsKey('nonce'), isFalse);
      expect(result.token, '1|abc');
    });

    test('each sign-in asks Google with a fresh nonce', () async {
      // Android's Credential Manager answers an unchanged request with the
      // same cached ID token, and the backend accepts a token once, so a
      // repeated request would be refused as a replay.
      final _FakeGoogleDriver driver = _FakeGoogleDriver();

      await driver.signIn();
      await driver.signIn();

      expect(driver.nonces, hasLength(2));
      expect(driver.nonces.first, hasLength(43));
      expect(driver.nonces.first, isNot(driver.nonces.last));
      for (final MagicRequest request in sent()) {
        expect((request.data as Map).containsKey('nonce'), isFalse);
      }
    });

    test('a canceled sheet becomes SocialAuthCancelledException', () async {
      final _FakeGoogleDriver driver = _FakeGoogleDriver(
        throwing: const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
        ),
      );

      await expectLater(
        driver.signIn(),
        throwsA(isA<SocialAuthCancelledException>()),
      );
      expect(sent(), isEmpty);
    });

    test(
      'another SDK failure is coded sdk_error; its detail is logged',
      () async {
        final _FakeGoogleDriver driver = _FakeGoogleDriver(
          throwing: const GoogleSignInException(
            code: GoogleSignInExceptionCode.clientConfigurationError,
            description: 'serverClientId missing',
          ),
        );

        await expectLater(
          driver.signIn(),
          throwsA(
            isA<SocialAuthException>()
                .having(
                  (e) => e is SocialAuthCancelledException,
                  'cancel',
                  false,
                )
                .having((e) => e.code, 'code', 'sdk_error')
                .having(
                  (e) => e.message,
                  'message',
                  isNot(contains('serverClientId')),
                ),
          ),
        );
        expect(
          log.entries.single,
          isA<FakeLogEntry>()
              .having((e) => e.level, 'level', 'error')
              .having((e) => e.message, 'message', contains('serverClientId')),
        );
      },
    );

    test('an account without an ID token is refused before any post', () async {
      final _FakeGoogleDriver driver = _FakeGoogleDriver(idToken: null);

      await expectLater(
        driver.signIn(),
        throwsA(
          isA<SocialAuthException>().having((e) => e.code, 'code', 'sdk_error'),
        ),
      );
      expect(sent(), isEmpty);
      expect(log.entries.single.message, contains('server_client_id'));
    });

    test('a backend refusal surfaces with its code', () async {
      http = Http.fake({
        '/auth/social/google/token': Http.response({
          'message': 'Taken.',
          'code': 'social_email_taken',
        }, 409),
      });

      await expectLater(
        _FakeGoogleDriver().signIn(),
        throwsA(
          isA<SocialAuthException>().having(
            (e) => e.code,
            'code',
            'social_email_taken',
          ),
        ),
      );
    });
  });

  group('signInWithExtra', () {
    test('posts the fields with the ID token', () async {
      final SocialDriver driver = _FakeGoogleDriver();

      await (driver as SocialSignInExtra).signInWithExtra({
        'referral_code': 'ABC',
        'nonce': 'mine',
      });

      expect(sent().single.data, {
        'referral_code': 'ABC',
        'id_token': 'google-id-token',
        'intent': 'signin',
      });
    });

    test('without fields posts what signIn posts', () async {
      await _FakeGoogleDriver().signInWithExtra(const {});

      expect(sent().single.data, {
        'id_token': 'google-id-token',
        'intent': 'signin',
      });
    });

    test('keeps nothing for the connect or confirm that follows', () async {
      final _FakeGoogleDriver driver = _FakeGoogleDriver();

      await driver.signInWithExtra({'referral_code': 'ABC'});
      await driver.connect(null);
      await driver.confirm();

      for (final MagicRequest request in sent().skip(1)) {
        expect((request.data as Map).keys, {'id_token', 'intent'});
      }
    });
  });

  group('native sheet', () {
    late _RecordingPlatform platform;

    setUp(() {
      platform = _RecordingPlatform();
      GoogleSignInPlatform.instance = platform;
    });

    test(
      'each sheet re-runs the platform init with a fresh nonce first',
      () async {
        final GoogleDriver driver = GoogleDriver(const {
          'server_client_id': 'web-client',
        }, platform: SocialPlatform.android);

        await driver.signIn();
        await driver.signIn();

        final List<int> sheets = [
          for (final (int i, String call) in platform.calls.indexed)
            if (call == 'authenticate') i,
        ];
        expect(sheets, hasLength(2));
        final List<InitParameters> sheetInits = [
          for (final int i in sheets) platform.inits[platform.calls[i - 1]]!,
        ];
        for (final InitParameters params in sheetInits) {
          expect(params.nonce, hasLength(43));
          expect(params.serverClientId, 'web-client');
          expect(params.clientId, isNull);
        }
        expect(sheetInits.first.nonce, isNot(sheetInits.last.nonce));
        expect(sent(), hasLength(2));
      },
    );
  });

  group('initialize', () {
    test('two drivers share one initialize call', () async {
      await _FakeGoogleDriver().signIn();
      await _FakeGoogleDriver().signIn();
      await _FakeGoogleDriver().signOut();

      expect(_FakeGoogleDriver.initializations, hasLength(1));
    });

    test('passes ios_client_id only on iOS, server_client_id on both', () {
      const Map<String, dynamic> config = {
        'ios_client_id': 'ios.apps.googleusercontent.com',
        'server_client_id': 'web.apps.googleusercontent.com',
      };

      final GoogleDriver ios = GoogleDriver(
        config,
        platform: SocialPlatform.ios,
      );
      final GoogleDriver android = GoogleDriver(
        config,
        platform: SocialPlatform.android,
      );

      expect(ios.clientId, 'ios.apps.googleusercontent.com');
      expect(android.clientId, isNull);
      expect(ios.serverClientId, 'web.apps.googleusercontent.com');
      expect(android.serverClientId, 'web.apps.googleusercontent.com');
    });

    test('an empty client id is no client id, so Info.plist applies', () {
      const Map<String, dynamic> config = {
        'ios_client_id': '',
        'server_client_id': '',
      };

      final GoogleDriver ios = GoogleDriver(
        config,
        platform: SocialPlatform.ios,
      );

      expect(ios.clientId, isNull);
      expect(ios.serverClientId, isNull);
    });
  });

  group('connect', () {
    test('posts intent connect with the proof', () async {
      final _FakeGoogleDriver driver = _FakeGoogleDriver();
      http = Http.fake({
        '/auth/social/google/token': Http.response({
          'data': {'provider': 'google', 'email': 'a@example.com'},
        }),
      });

      final SocialAuthResult result = await driver.connect({'password': 'x'});

      expect(sent().single.data, {
        'id_token': 'google-id-token',
        'intent': 'connect',
        'password': 'x',
      });
      expect(result.connectedProvider, 'google');
    });

    test('beginConnect opens the sheet only when its call runs', () async {
      final _FakeGoogleDriver driver = _FakeGoogleDriver();

      final Future<SocialAuthResult> Function() finish = await driver
          .beginConnect(null);

      expect(driver.sheets, 0);
      await finish();
      expect(driver.sheets, 1);
      expect(sent().single.data, {
        'id_token': 'google-id-token',
        'intent': 'connect',
      });
    });
  });

  test(
    'confirm posts intent confirm and reads the confirmation token',
    () async {
      http = Http.fake({
        '/auth/social/google/token': Http.response({
          'data': {'confirmation_token': 'c0nf'},
        }),
      });

      final SocialAuthResult result = await _FakeGoogleDriver().confirm();

      expect(sent().single.data, {
        'id_token': 'google-id-token',
        'intent': 'confirm',
      });
      expect(result.confirmationToken, 'c0nf');
    },
  );

  group('signOut', () {
    test('signs the SDK out after the memoized initialize', () async {
      final _FakeGoogleDriver driver = _FakeGoogleDriver();

      await driver.signOut();

      expect(_FakeGoogleDriver.initializations, hasLength(1));
      expect(driver.sdkSignOuts, 1);
    });

    test('never touches the SDK off iOS and Android', () async {
      final _FakeGoogleDriver driver = _FakeGoogleDriver(
        platform: SocialPlatform.macos,
      );

      await driver.signOut();

      expect(_FakeGoogleDriver.initializations, isEmpty);
      expect(driver.sdkSignOuts, 0);
    });
  });
}

/// The platform side of `google_sign_in`, recording each call in order.
///
/// Every `init` is logged as `init#<n>` and its parameters kept under that
/// name, so a test can read which init ran right before a sheet.
class _RecordingPlatform extends GoogleSignInPlatform {
  final List<String> calls = [];

  final Map<String, InitParameters> inits = {};

  @override
  Future<void> init(InitParameters params) async {
    final String name = 'init#${inits.length}';
    inits[name] = params;
    calls.add(name);
  }

  @override
  Future<AuthenticationResults?> attemptLightweightAuthentication(
    AttemptLightweightAuthenticationParameters params,
  ) async => null;

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    calls.add('authenticate');

    return const AuthenticationResults(
      user: GoogleSignInUserData(email: 'a@example.com', id: '1'),
      authenticationTokens: AuthenticationTokenData(idToken: 'google-id-token'),
    );
  }

  @override
  bool authorizationRequiresUserInteraction() => false;

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(
    ClientAuthorizationTokensForScopesParameters params,
  ) async => null;

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(
    ServerAuthorizationTokensForScopesParameters params,
  ) async => null;

  @override
  Future<void> signOut(SignOutParams params) async {}

  @override
  Future<void> disconnect(DisconnectParams params) async {}
}

/// A [GoogleDriver] with the platform channel stood in for; the memoized
/// initialize and every post are the real ones.
class _FakeGoogleDriver extends GoogleDriver {
  _FakeGoogleDriver({
    this.throwing,
    this.idToken = 'google-id-token',
    SocialPlatform platform = SocialPlatform.android,
  }) : super(const {'server_client_id': 'web-client'}, platform: platform);

  /// Every SDK initialize, across all instances.
  static final List<_FakeGoogleDriver> initializations = [];

  final Object? throwing;

  final String? idToken;

  int sheets = 0;

  int sdkSignOuts = 0;

  /// The nonce of every sheet this driver opened, in order.
  final List<String> nonces = [];

  @override
  Future<void> initializeSdk() async => initializations.add(this);

  @override
  Future<String?> nativeSignIn(String nonce) async {
    sheets++;
    nonces.add(nonce);
    if (throwing != null) throw throwing!;

    return idToken;
  }

  @override
  Future<void> signOutSdk() async => sdkSignOuts++;
}
