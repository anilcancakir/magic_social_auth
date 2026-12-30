# Installation

Social sign-in for Flutter apps built on the Magic Framework, against the `magic-starter-laravel` backend: native Google and Apple sheets on mobile, a backend-hosted browser flow (PKCE) for GitHub, Microsoft and everything else, on iOS, Android and web.

- [Requirements](#requirements)
- [Install the Package](#install-the-package)
- [Run social:install](#run-socialinstall)
- [What social:install Writes](#what-socialinstall-writes)
- [Run social:doctor](#run-socialdoctor)
- [Sign-Up Fields in an Earlier Bridge](#sign-up-fields-in-an-earlier-bridge)
- [Backend Environment](#backend-environment)
- [Provider Consoles](#provider-consoles)
- [Platform Notes](#platform-notes)
- [Without magic_starter](#without-magic_starter)
- [Manual Setup](#manual-setup)
- [Verify the Installation](#verify-the-installation)
- [Related Documentation](#related-documentation)

<a name="requirements"></a>
## Requirements

| Dependency | Version |
|:-----------|:--------|
| Dart SDK | `^3.13.0` |
| Flutter | `>=3.47.0` |
| `magic` | `>=1.17.0 <3.0.0` |
| `dowel` | `^1.0.0` |
| `google_sign_in` | `^7.2.0` |
| `sign_in_with_apple` | `^8.2.0` |
| `flutter_web_auth_2` | `>=5.1.0 <7.0.0` |
| `crypto` | `^3.0.8` |
| Backend | `magic-starter-laravel` with the `social-login` feature on |

The Dart and Flutter floors are inherited from `magic`.

> [!NOTE]
> `flutter_web_auth_2` 6 drops Android Gradle Plugin 8 and builds with AGP 9, Gradle 9 and `minSdk` 24. An app still on AGP 8 pins `flutter_web_auth_2: ^5.1.0` in its own `pubspec.yaml`.

The backend side (routes, provider keys, the error codes) is documented in magic-starter-laravel's `doc/basics/social-login.md` and `doc/basics/account-deletion.md`; this package is its client and the two must agree on every value listed under [Backend Environment](#backend-environment).

<a name="install-the-package"></a>
## Install the Package

Add the package, then run `plugin:install`. It registers the dowel commands (`social:install`, `social:doctor`) and adds `SocialAuthServiceProvider` to the providers list in `lib/config/app.dart`:

```bash
flutter pub add magic_social_auth
dart run magic:dowel plugin:install magic_social_auth
```

<a name="run-socialinstall"></a>
## Run social:install

One non-interactive run leaves the app ready to sign in. Replace the values with your own:

```bash
dart run magic:dowel social:install \
  --providers=google,apple,github,microsoft \
  --google-ios-client-id=123-abc.apps.googleusercontent.com \
  --google-server-client-id=123-def.apps.googleusercontent.com \
  --ios-scheme=myapp \
  --android-callback=https://auth.example.com/auth/social
```

Preview without writing anything:

```bash
dart run magic:dowel social:install --dry-run
```

Every flag is optional; an omitted value is written as an empty string in the config and `social:doctor` names it until you fill it.

### Flags

| Flag | Default | What it does |
|:-----|:--------|:-------------|
| `--providers=` | `google,apple,github,microsoft` | Comma-separated providers to enable. Each becomes `enabled: true` in the config, the rest `enabled: false`. An unknown name stops the run. Google and Apple only add their native iOS edits when they are in the list. |
| `--google-ios-client-id=` | empty | The Google iOS OAuth client id (`123-abc.apps.googleusercontent.com`). Written to the config as `google.ios_client_id`; with `google` in `--providers` it is also written to `Info.plist` as `GIDClientID`, and its reversed form (`com.googleusercontent.apps.123-abc`) is registered as a URL scheme. |
| `--google-server-client-id=` | empty | The Google web OAuth client id, the audience the backend verifies. Written to the config as `google.server_client_id`; with `google` in `--providers` it is also written to `Info.plist` as `GIDServerClientID`. |
| `--ios-scheme=` | empty | The custom URL scheme the browser flow returns to on iOS (`myapp`). Written to the config as `callback.ios` = `myapp://auth/social`. A value that is not a URL scheme stops the run. |
| `--android-callback=` | empty | The https App Link the browser flow returns to on Android (`https://auth.example.com/auth/social`). Written to the config as `callback.android` and declared as the `CallbackActivity` intent filter (host and path). Must be an https URL with a host and a path, without a query or fragment; use a host your app's other App Link filters do not claim (see [Android](#android)). |
| `--force` | off | Overwrite files that were changed since the last install, or that the installer did not write. Without it such a file is reported as a conflict and the run exits 1. |
| `--dry-run` | off | Print every staged operation and write nothing. |
| `--non-interactive` | off | Inherited from every dowel install command. `social:install` asks no questions, so it changes nothing; it is safe to pass in CI. |
| `--no-bootstrap` | off | Inherited from every dowel install command. `social:install` does not read it, and the post-install message is printed either way. |

The Google client ids must look like `123-abc.apps.googleusercontent.com`; anything else stops the run before a file is touched.

<a name="what-socialinstall-writes"></a>
## What social:install Writes

| Target | Written when | Content |
|:-------|:-------------|:--------|
| `lib/config/app.dart` | always | `SocialAuthServiceProvider` is added to the providers list. |
| `lib/config/social_auth.dart` | always | The config (see [Configuration](./configuration.md)), and `() => socialAuthConfig` is added to `Magic.init`'s `configFactories` in `lib/main.dart`. |
| `ios/Runner/Info.plist` | `google` enabled and `--google-ios-client-id` given | `GIDClientID` and the reversed client id as a `CFBundleURLTypes` scheme. |
| `ios/Runner/Info.plist` | `google` enabled and `--google-server-client-id` given | `GIDServerClientID`. |
| Every entitlements file the iOS app target signs with | `apple` enabled | `com.apple.developer.applesignin` = `[Default]`, merged into any array the file already has. A project that signs with no entitlements file gets `ios/Runner/Runner.entitlements` and the target is pointed at it. |
| `android/app/src/main/AndroidManifest.xml` | `--android-callback` given | The `com.linusu.flutter_web_auth_2.CallbackActivity` activity: `exported="true"`, `taskAffinity=""`, one `autoVerify` intent filter (`VIEW`, `DEFAULT`, `BROWSABLE`, scheme `https`, the callback's host and path). An existing activity with different filters is never rewritten; the install warns with the block it expected. |
| `web/auth.html` | the project has a `web/` directory | The page the web popup posts its result back through. |
| `lib/app/providers/social_auth_starter_service_provider.dart` | `magic_starter` is in `pubspec.yaml` | The bridge that plugs this package into the starter's screens, registered in `lib/config/app.dart`. It sends [sign-up fields](#sign-up-fields-in-an-earlier-bridge) when `pubspec.lock` resolves `magic_starter` 2.10.0 or newer. |

The browser flow's iOS custom scheme is not registered in `Info.plist`: the iOS web authentication session delivers the return only to the app that started it. The Android Google sign-in needs no manifest edit.

<a name="run-socialdoctor"></a>
## Run social:doctor

```bash
dart run magic:dowel social:doctor
```

Every way of getting the native half wrong is silent: a sign-in sheet that closes at once, a button that does nothing, a review rejection months later. The doctor reads `lib/config/social_auth.dart`, `Info.plist`, the entitlements files the app target signs with, `AndroidManifest.xml`, `web/` and the pubspec, and names what is missing. A section is printed only when the project has that platform. It exits 0 when every check passes and 1 otherwise.

| Section | Checks |
|:--------|:-------|
| Config | The config exists; at least one provider is enabled; `google.ios_client_id` and `google.server_client_id` are set when Google is on; `callback.ios` is set when a browser-flow provider needs it on iOS; `callback.android` is set and is an https URL with a host and a path when a browser-flow provider needs it on Android. |
| iOS | `Info.plist` has `GIDClientID`, `GIDServerClientID` and the reversed client id URL scheme; Sign in with Apple is in every entitlements file the app target signs with; Apple is not disabled while another provider is enabled (App Store guideline 4.8 asks an iOS app that offers another third-party sign-in to offer Sign in with Apple too). |
| Android | The `CallbackActivity` is declared with `exported="true"`, `taskAffinity=""` and an `autoVerify` https filter for the callback; no other activity's App Link filter overlaps the callback. |
| Web | `web/auth.html` exists and posts the `flutter-web-auth-2` message back to the app. |
| magic_starter bridge | Only when `magic_starter` is a dependency: the bridge file exists and `SocialAuthStarterServiceProvider` is registered in `lib/config/app.dart`. A hint, which does not change the exit code, when `magic_starter` is 2.10.0 or newer and the bridge does not implement `MagicStarterSocialSignInExtra`, or when it is 2.14.0 or newer and the bridge does not hand on `SocialAuthException.data`. |

Without `lib/config/social_auth.dart` the doctor reports only the Config section. It cannot prove that an Android App Link verifies (Google fetches `assetlinks.json` at install time) or that a provider console lists the callback; those stay a device and a console check.

<a name="sign-up-fields-in-an-earlier-bridge"></a>
## Sign-Up Fields in an Earlier Bridge

A bridge published by an earlier version of this package, or while the app was on a `magic_starter` older than 2.10.0, does not receive the starter's [sign-up fields](../basics/flows.md#sign-up-fields). Running `social:install` again with your flags publishes the current one. It publishes nothing when you have edited any file it wrote, such as the config or `web/auth.html`, unless you pass `--force`, which rewrites them all from the templates. In a bridge you edited by hand, or to keep your edits, add the second interface,

```dart
class AppSocialAuth
    implements MagicStarterSocialAuth, MagicStarterSocialSignInExtra {
```

and replace `signIn` with these two methods:

```dart
@override
Future<Map<String, dynamic>> signIn(String provider) {
  return signInWithExtra(provider, const <String, Object>{});
}

@override
Future<Map<String, dynamic>> signInWithExtra(
  String provider,
  Map<String, Object> extra,
) {
  _appleName = null;

  return _guard(() async {
    final SocialDriver driver = SocialAuth.driver(provider);
    final bool fieldsDropped = extra.isNotEmpty && driver is! SocialSignInExtra;
    assert(!fieldsDropped, 'The $provider driver cannot send sign-up fields.');
    if (fieldsDropped) {
      Log.warning('The $provider social driver cannot send sign-up fields.');
    }

    final SocialAuthResult result = await switch (driver) {
      final SocialSignInExtra sender when extra.isNotEmpty =>
        sender.signInWithExtra(extra),
      _ => driver.signIn(),
    };
    if (result is AppleSignInResult && !result.isTwoFactor) {
      _rememberAppleName(result);
    }

    return _signInBody(result);
  });
}
```

From `magic_starter` 2.14.0 on, the starter waits for a [mailed link confirmation](../basics/flows.md#errors) when the bridge tells it what came with the refusal. In an earlier bridge add `data` to the last line of `_guard`:

```dart
throw MagicStarterSocialException(
  code: error.code,
  message: error.message,
  data: error.data,
);
```

<a name="backend-environment"></a>
## Backend Environment

After the checks, the doctor prints the `.env` lines of `magic-starter-laravel` that mirror your config, and the callback each provider console has to list. This is the shape (values come from your config; angle brackets are yours to fill):

```
Backend env (magic-starter-laravel)
  MAGIC_STARTER_SOCIAL_PROVIDERS=google,apple,github,microsoft
  MAGIC_STARTER_SOCIAL_IOS_REDIRECT=myapp://auth/social
  MAGIC_STARTER_SOCIAL_ANDROID_REDIRECT=https://auth.example.com/auth/social
  MAGIC_STARTER_SOCIAL_WEB_REDIRECT=https://<app origin>/auth.html
  MAGIC_STARTER_SOCIAL_GOOGLE_AUDIENCES=123-abc.apps.googleusercontent.com,123-def.apps.googleusercontent.com
  MAGIC_STARTER_SOCIAL_APPLE_AUDIENCES=<ios bundle id>
  MAGIC_STARTER_APPLE_TEAM_ID=
  MAGIC_STARTER_APPLE_KEY_ID=
  MAGIC_STARTER_APPLE_PRIVATE_KEY=
  MAGIC_STARTER_APPLE_BUNDLE_ID=<ios bundle id>
  MAGIC_STARTER_APPLE_SERVICES_ID=
  https://<api host>/magic-starter/social/google/callback
  https://<api host>/magic-starter/social/apple/callback
  https://<api host>/magic-starter/social/github/callback
  https://<api host>/magic-starter/social/microsoft/callback
```

The Apple lines appear only when Apple is enabled, the Google audiences line only when Google is, and one callback URL is printed per enabled provider.

- `MAGIC_STARTER_SOCIAL_IOS_REDIRECT` and `MAGIC_STARTER_SOCIAL_ANDROID_REDIRECT` must equal `social_auth.callback.ios` and `social_auth.callback.android` exactly. The backend takes the redirect target only from its own config, so a mismatch means the browser lands somewhere the app is not listening.
- `MAGIC_STARTER_SOCIAL_WEB_REDIRECT` is the app's own `auth.html`, on the origin the web build is served from.
- The Google audiences are the client ids whose ID tokens the backend accepts: the iOS client id and the web (server) client id.
- The browser flow starts at `<network.drivers.api.base_url>/auth/social/{provider}/redirect`, so the app's `network.drivers.api.base_url` has to be the backend's API base.

<a name="provider-consoles"></a>
## Provider Consoles

Register the fixed callback URL in every provider console. It does not use the backend's route prefix:

```
https://<api host>/magic-starter/social/{provider}/callback
```

| Provider | In the console |
|:---------|:---------------|
| Google | A **web** OAuth client with the callback as an authorised redirect URI; its client id is `--google-server-client-id`. An **iOS** OAuth client for the app's bundle id; its client id is `--google-ios-client-id`. An **Android** OAuth client for the app's package name and signing SHA-1. |
| Apple | A **Services ID** with the callback as a return URL (the browser flow runs as this client, for Android and web). A **Sign in with Apple key** (`.p8`) for the Team ID and Key ID. The iOS app's capability for Sign in with Apple (the entitlement `social:install` writes). Optionally, `https://<api host>/magic-starter/social/apple/notifications` as the server-to-server notification endpoint. |
| GitHub | An **OAuth app** whose authorisation callback URL is the callback. |
| Microsoft | An **Entra app registration** with the **Web** platform and the callback as a redirect URI. The backend uses the `common` tenant unless `MICROSOFT_TENANT` says otherwise. |

Client secrets and Apple's key live in the backend's environment, never in the Flutter app. See magic-starter-laravel's `doc/basics/social-login.md` for the `config/services.php` keys.

<a name="platform-notes"></a>
## Platform Notes

### iOS

- Google and Apple sign in through their native sheets. GitHub and Microsoft open a web authentication session and return through the custom scheme from `--ios-scheme`.
- The callback is a custom scheme on purpose: an https callback needs iOS 17.4. The session delivers the return only to the app that started it, so a custom scheme is safe.
- Confirming an identity (the step-up) opens an ephemeral session, so the provider asks for the account again instead of waving a remembered one through.
- Sign in with Apple hands out the user's name on the first authorisation only. `AppleSignInResult.givenName` and `familyName` carry it; pass them on to a profile update or they are lost.

### Android

- Google signs in through the native SDK; Apple, GitHub and Microsoft use the browser flow.
- The callback is an https App Link on a **dedicated host** (`auth.example.com`), not the app's main domain. The app's other App Link filters must not claim that host: when one does, Android may open that activity instead of the callback activity, and `social:doctor` flags the overlap.
- The host must serve a Digital Asset Links file (`/.well-known/assetlinks.json`) for the app, since the filter is `autoVerify`.
- On `flutter_web_auth_2` 5, an Auth Tab whose App Link verification failed closes at once and reports a plain cancel (flutter_web_auth_2 issue 215), so a cancel is not always the user's. The cancel copy invites a retry. Version 6 retries such a flow once in a regular Custom Tab instead.
- A misconfigured Google client (SHA-1, package name, `server_client_id`) is also reported as a cancel by the SDK.
- The package never sets `preferEphemeral` on Android.

### Web

- Every provider uses the browser flow in a popup. `web/auth.html` receives the callback inside the popup and posts it back to the app.
- The popup must open from the tap itself: call `SocialAuth.driver(name).signIn()` straight from the tap handler, with no `await` before it. `SocialAuthButtons` calls `onPressed` synchronously for this reason.
- Serve `auth.html` without a `Cross-Origin-Opener-Policy` header. A same-origin one can sever the popup's link to the app (`window.opener`); `auth.html` then falls back to writing the result to `localStorage`, which `flutter_web_auth_2` polls.
- A new click supersedes a popup that is still pending; only the newest flow spends its code.

### tvOS, macOS, Windows, Linux

Not supported. `SocialAuth.supports(name)` answers `false` and `SocialAuthButtons` renders nothing for the provider. flutter-tvos reports an Apple TV as iOS, so tvOS is told apart through `MagicPlatform.isTvOS` and no native Google or Apple SDK is reached there.

<a name="without-magic_starter"></a>
## Without magic_starter

The package works on its own: the drivers answer a `SocialAuthResult` and the app decides what a session, a 2FA challenge or a cancelled deletion means (see [Flows](../basics/flows.md)). Without `magic_starter` there is no bridge, so the app owns one more thing: **sign Google out on its own sign-out.** The Google SDK keeps its own session; if it is not signed out, the next sign-in skips the account picker. The bridge does this for starter apps on every transition to signed-out. In an app without it:

```dart
import 'dart:async';

import 'package:magic/magic.dart';
import 'package:magic_social_auth/magic_social_auth.dart';

void signGoogleOutOnSignOut() {
  Auth.stateNotifier.addListener(() {
    if (!Auth.check() && SocialAuth.supports('google')) {
      unawaited(SocialAuth.driver('google').signOut());
    }
  });
}
```

Call the driver by name rather than `SocialAuth.signOut()`: the manager only signs out drivers it has cached in this process, and a session restored at boot has created none. The `SocialAuth.supports('google')` guard keeps the listener from throwing: `SocialAuth.driver('google')` throws `ProviderNotConfiguredException` when Google is disabled, while `supports()` answers `false` for a disabled or unsupported provider. On the web Google runs through a `RedirectDriver`, whose `signOut()` does nothing.

<a name="manual-setup"></a>
## Manual Setup

`social:install` is the supported path. To wire it by hand, register the provider and the config factory,

```dart
// lib/config/app.dart
(app) => SocialAuthServiceProvider(app),
```

```dart
// lib/main.dart
await Magic.init(
  configFactories: [
    () => appConfig,
    () => socialAuthConfig,
  ],
);
```

and make the native edits listed under [What social:install Writes](#what-socialinstall-writes). `SocialAuthManager.createUser` delegates to `Auth.manager.createUser`, which uses the app's registered user factory.

<a name="verify-the-installation"></a>
## Verify the Installation

```dart
import 'package:magic_social_auth/magic_social_auth.dart';

if (SocialAuth.supports('google')) {
  // Google is available on this platform.
}
```

Then run `social:doctor` and sign in once per provider on a device.

<a name="related-documentation"></a>
## Related Documentation

- [Configuration](./configuration.md): every `social_auth` key.
- [Drivers](../basics/drivers.md): the driver contract and the platform matrix.
- [Flows](../basics/flows.md): the browser and native token flows, errors and guarantees.
- [Architecture overview](../architecture/overview.md): how the manager, drivers and flow client fit together.
- [Connected accounts in magic_starter](https://anilcancakir.com/magic/docs/starter/basics/connected-accounts): the starter screens the bridge feeds.
