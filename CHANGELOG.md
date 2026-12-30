# Changelog

## [Unreleased]

## [2.2.0] - 2026-12-30

### Added

- **A refused sign-in carries what the backend sent with the refusal.** `SocialAuthException.data` holds the `data` object of the refusal's body and is `null` when there is none; `toString()` leaves it out, because it can hold a secret. With the `social-link-confirmation` feature of `magic-starter-laravel` 1.17.0, a sign-in that meets an address with an account answers `social_link_confirmation_required`, and `data` has the `handle` that takes the session once the mailed link is confirmed. (`lib/src/exceptions/social_auth_exception.dart`, `doc/basics/flows.md`)
- **The published `magic_starter` bridge hands that data to the starter.** `social:install` writes it when `pubspec.lock` resolves `magic_starter` 2.14.0 or newer. A bridge published earlier keeps working without it: `social:doctor` points it out as a hint, and the installation page shows the line to add. (`assets/stubs/install/`, `lib/src/cli/`)

### Changed

- **A browser sign-in whose callback carries both `error` and `code` exchanges the code.** The exchange answers the refusal in full, and that is what `signIn` throws; before, only the `error` was read. An exchange that fails without a code of its own leaves the `error` standing. A callback with an `error` alone, a connect and a confirm behave as before. (`lib/src/flow/social_flow.dart`)
- **magic 2 is allowed: the range is `>=1.17.0 <3.0.0`.** Nothing changes for an app that stays on magic 1. An app that moves to magic 2 reads its upgrade guide first. (`pubspec.yaml`)

## [2.1.0] - 2026-12-26

### Added

- **A social sign-in can send the app's own sign-up fields, such as a referral code.** `SocialSignInExtra.signInWithExtra(extra)`, implemented by `GoogleDriver`, `AppleDriver` and `RedirectDriver`, with `SocialFlow.signInWithExtra` and `SocialFlow.tokenWithExtra` under it. Which request carries the fields depends on the flow: a native sheet sends them on the ID token post, the request that creates a new account; the browser flow sends them on the code exchange, and by then the backend has already created a new account in the provider's callback. They are never put in the redirect URL, the package's own keys are dropped from them, and a connect or a confirm takes none. Without fields nothing changes. With them, a `SocialFlow` subclass that overrides `token` or `authorize`, or a driver subclass that overrides `signIn`, does not see that sign-in through the override. (`lib/src/contracts/social_sign_in_extra.dart`, `lib/src/flow/social_flow.dart`, `lib/src/drivers/`) [#47](https://github.com/anilcancakir/magic_social_auth/issues/47)
- **The published `magic_starter` bridge sends the starter's sign-up fields.** `social:install` publishes it with `MagicStarterSocialSignInExtra` when `pubspec.lock` resolves `magic_starter` 2.10.0 or newer, and without it on an older one. A driver that does not implement `SocialSignInExtra` signs in without the fields, with an assert in debug and a `Log.warning` in release. The starter's stock login and register views send no fields, so an app passes them from its own view. A bridge published earlier is left as it is: `social:doctor` points it out as a hint, and the installation page shows the lines to add. (`assets/stubs/install/`, `lib/src/cli/`) [#47](https://github.com/anilcancakir/magic_social_auth/issues/47)

## [2.0.1] - 2026-12-24

### Changed

- **The `magic` floor rises to `^1.17.0`.** 1.17.0 is the first release with `Http.withoutSession`, which a sign-in is sent through. (`pubspec.yaml`, `example/pubspec.yaml`, `README.md`, `llms.txt`, `doc/getting-started/installation.md`, `skills/magic-social-auth/SKILL.md`, `CLAUDE.md`) [#45](https://github.com/anilcancakir/magic_social_auth/pull/45)

### Fixed

- **A refused social sign-in no longer ends the session that is already open.** An app that keeps a guest signed in while the person signs in sent the guest's token with the sign-in, and magic's auth interceptor read the backend's 401 for a bad provider token as the end of the guest's session. The ID token post with `intent` `signin` and the code exchange of a sign-in now go through `Http.withoutSession`, so they carry no token and their 401 is the caller's to handle. A connect and a confirm act on the open session and are sent as before, and so is an `exchange` called directly, which does not know whether its flow was a sign-in. A `SocialFlow` subclass that overrides `exchange` still sees the exchange of a connect and of a confirm, but no longer that of a sign-in. A custom network driver that does not implement `LeavesSessionOut` gets a plain `Http.post`, so it still sends the open session's token. (`lib/src/flow/social_flow.dart`, `doc/basics/flows.md`) [#45](https://github.com/anilcancakir/magic_social_auth/pull/45)

## [2.0.0] - 2026-12-01

### Added

- **BREAKING: `SocialPlatform` gains `tvos`.** A consumer's exhaustive `switch` over `SocialPlatform` stops compiling until it adds a `tvos` arm, hence the major version. `SocialPlatformExtension.current` answers it on Apple TV, where the Dart VM reads iOS and the Google and Apple sign-in SDKs have no tvOS half. A sign-in, confirm or connect flow started there throws `UnsupportedPlatformException` before any SDK or backend call (a connect refuses before it requests its link ticket, and so does a connect on macOS, Windows or Linux, which used to mint a ticket first), and no driver lists `tvos`, so `SocialAuthButtons` draws none. `SocialAuthManager` builds the redirect driver for every built-in provider there, never `GoogleDriver`, so Google never reaches its SDK; a driver registered with `extend()` is used as registered, so its author handles tvOS. The answer comes from `MagicPlatform.isTvOS`; every other platform answers as before. (`lib/src/models/social_platform.dart`, `lib/src/models/social_platform_io.dart`, `lib/src/flow/social_flow.dart`, `lib/src/social_auth_manager.dart`)

### Changed

- **The `magic` floor rises to `^1.3.0`.** 1.3.0 is the first release with `MagicPlatform` (`isTvOS`), which the tvOS detection reads. (`pubspec.yaml`, `example/pubspec.yaml`, `README.md`, `llms.txt`, `doc/getting-started/installation.md`, `skills/magic-social-auth/SKILL.md`, `CLAUDE.md`)
- **The browser flow accepts `flutter_web_auth_2` 6.** The constraint is now `>=5.1.0 <7.0.0`. Version 6 drops Android Gradle Plugin 8 and needs `minSdk` 24; an app still on AGP 8 pins `flutter_web_auth_2: ^5.1.0` itself. No API this package calls changed. (`pubspec.yaml`, `doc/getting-started/installation.md`)

## [1.0.3] - 2026-12-01

### Fixed

- **A second Google sign-in on Android no longer fails as a replay.** Android's Credential Manager answered an unchanged request with the same cached ID token while it was still valid, and the backend accepts a token once, so signing out and back in with Google showed "Could not verify your identity". `GoogleDriver` now asks Google with a fresh nonce on every sheet, so each sign-in mints a new token; the backend still receives no nonce. (`lib/src/drivers/google_driver.dart`, `doc/basics/`)

### Changed

- **The README shows the plugin's own logo instead of the Magic logo.** `.github/logo.png`, a 512 pixel PNG of the mark the docs site serves, replaces `.github/magic-logo.svg`. (`README.md`, `.github/`)

## [1.0.2] - 2026-11-15

### Changed

- **The package page is `https://anilcancakir.com/magic/social_auth` and every documentation link sits under `https://anilcancakir.com/magic/docs/social_auth`.** (`pubspec.yaml`, `README.md`, `llms.txt`, `doc/`)
- **The pub.dev topic `socialite` becomes `social-login`.** `socialite` matched no other package, so it never led to a topic page. (`pubspec.yaml`)

### Fixed

- **The `icon_class` default is stated per provider.** Google and Microsoft default to `w-5 h-5`; GitHub and Apple default to `fill-slate-900 dark:fill-white`, which sets a fill and no size. The page said every provider defaults to `w-5 h-5`. (`doc/getting-started/configuration.md`)
- **The next steps printed after `plugin:install` and `social:install` no longer send you to a config file that does not exist yet.** Step 1 now says to write `lib/config/social_auth.dart` with the flags of `social:install`. (`install.yaml`)
- **The README and the installation page say what `plugin:install` does.** It registers the dowel commands and adds `SocialAuthServiceProvider` to `lib/config/app.dart`. (`README.md`, `doc/getting-started/installation.md`)
- **The configuration page documents the `SocialAuthButtons` parameters.** `onPressed`, `loadingProvider`, `mode`, `labelBuilder`, `className` and `buttonClassName` now have a reference table. (`doc/getting-started/configuration.md`)
- **The Google sign-out sample checks `SocialAuth.supports('google')` first.** Without the guard `SocialAuth.driver('google')` throws `ProviderNotConfiguredException` when Google is disabled. (`doc/basics/flows.md`, `llms.txt`)
- **The agent skill listing is shorter.** (`skills/magic-social-auth/SKILL.md`)

## [1.0.1] - 2026-11-15

### Added

- **An `llms.txt` for coding agents.** One file at the repository root describes the public API, the flows and the platform rules.
- **A `magic-social-auth` agent skill.** Install it with `npx skills add anilcancakir/magic_social_auth`.
- **A runnable `example/` app.** It lists each provider with the driver it resolves to and a sign-in button.

### Changed

- **The pub.dev listing leads with the job and points at the new home.** A new description, the homepage `https://anilcancakir.com/magic/social_auth`, and the repository and issue tracker under `anilcancakir`; the `documentation` key is gone. (`pubspec.yaml`)
- **The README and the `doc/` pages are rewritten.** The package has no disconnect method; unlinking a provider is the backend's `DELETE user/social-accounts/{provider}`.

## [1.0.0] - 2026-11-14

### Changed

- **First stable release: version 1.0.0 replaces the planned 0.1.0 and requires `magic ^1.0.0` and `dowel ^1.0.0`; no API change beyond what is listed below.**
- **BREAKING: the CLI moved from `fluttersdk_artisan` to `dowel`.** `MagicSocialAuthArtisanProvider` is now `MagicSocialAuthDowelProvider` (file `social_auth_dowel_provider.dart`), still exported from `package:magic_social_auth/cli.dart`. Re-run `dart run magic:dowel plugin:install magic_social_auth` to register it under `.dowel/`. (`lib/cli.dart`, `lib/src/cli/`, `install.yaml`, `pubspec.yaml`)
- **The SDK floor is Dart `^3.13.0` and Flutter `>=3.47.0`.** Inherited from `magic` 1.0.0. The widget test imports `material_ui`, so it is a dev dependency. (`pubspec.yaml`, `test/ui/social_auth_buttons_test.dart`)
- **Direct dependencies move to their latest releases.** `crypto` `^3.0.7` to `^3.0.8` and `dowel` `^1.0.0`. (`pubspec.yaml`)

## [0.0.11] - 2026-10-14

### Changed

- **Every sibling floor names this batch's release.** `magic` moves `^0.0.28` to `^0.0.29`; `fluttersdk_artisan` stays at `^0.0.20`. The old range already admitted 0.0.29, so a fresh `pub get` resolves nothing differently; what changes is that the floor names the release this package is verified against. magic 0.0.29 adds two abstract members to `BroadcastChannel` (`isSubscribed`, `onSubscriptionChanged`) and a `webOnlyWindowName` parameter to `LaunchAdapter.launch()`, and pulls wind 1.9.0, where `tracking-*` is em; this package implements neither contract and `SocialAuthButtons` writes no `tracking-*` class, so none of it reaches it. The requirements table in `doc/getting-started/installation.md` quotes the new floor. (`pubspec.yaml`, `doc/getting-started/installation.md`)

## [0.0.10] - 2026-10-13

### Changed

- **Every sibling floor names this batch's release.** `magic` moves `^0.0.27` to `^0.0.28` and `fluttersdk_artisan` `^0.0.19` to `^0.0.20`. The old ranges already admitted the new versions, so a fresh `pub get` resolves nothing differently; what changes is that the floors name the releases this package is verified against. Neither magic 0.0.28 nor artisan 0.0.20 is breaking; artisan 0.0.20 makes a connected command that reaches an extension the app has not registered yet print one retry line and exit 75 instead of an RPC stack, and this package calls no extension, so `social:install` and `social:doctor` behave as before. The requirements table in `doc/getting-started/installation.md` quotes the new floors. (`pubspec.yaml`, `doc/getting-started/installation.md`)

## [0.0.9] - 2026-10-09

### Changed

- **Every sibling floor names this batch's release.** `magic` moves `^0.0.24` to `^0.0.27` and `fluttersdk_artisan` `^0.0.18` to `^0.0.19`. The old ranges already admitted the new versions, so a fresh `pub get` resolves nothing differently; what changes is that the floors name the releases this package is verified against. None of magic 0.0.25 to 0.0.27 or artisan 0.0.19 is breaking; artisan 0.0.19 widens its `xml` constraint to admit 7.x, which a consumer now inherits. The requirements table in `doc/getting-started/installation.md` quotes the new floors. (`pubspec.yaml`, `doc/getting-started/installation.md`)

## [0.0.8] - 2026-10-05

Requires `magic-starter-laravel` with its redesigned social login (`auth/social/{provider}/redirect`, `auth/social/exchange`, `auth/social/{provider}/token`, `user/social-accounts/link-ticket`).

### Added

- **Sign in with Apple, native on iOS.** `AppleDriver` opens the system sheet with the lowercase sha256 hex of a fresh nonce, then posts the identity token, the raw nonce and the authorization code to `auth/social/apple/token`. The nonce is new per sheet; the backend refuses one it has seen. The result is an `AppleSignInResult`, which carries the `givenName` and `familyName` Apple shares on the first authorization only. Apple on Android and the web goes through the browser flow. (`lib/src/drivers/apple_driver.dart`, `lib/src/flow/nonce.dart`)
- **A backend-hosted browser flow with PKCE for GitHub, Microsoft, Apple on Android and web, and Google on the web.** `RedirectDriver` mints a `Pkce` pair (64-character verifier, 43-character S256 challenge), opens `<network.drivers.api.base_url>/auth/social/{provider}/redirect?platform=&challenge=` through `flutter_web_auth_2`, takes the one-time code from the callback and trades it with the verifier at `auth/social/exchange`. iOS returns through a custom scheme, Android through an https App Link (Auth Tab with `httpsHost` and `httpsPath`), the web through a popup and `web/auth.html`. A refusal arrives as `SocialAuthException` with the backend's `code`. `preferEphemeral` is never set on Android. (`lib/src/drivers/redirect_driver.dart`, `lib/src/flow/social_flow.dart`, `lib/src/flow/pkce.dart`, `lib/src/flow/web_flow_slot.dart`)
- **`signIn`, `beginConnect`, `connect` and `confirm` on every driver, all answering a `SocialAuthResult`.** `connect(proof)` links a provider to the signed-in account; `proof` is the step-up field the account can give (`password`, `code` or `confirmation_token`) and `null` for a guest. `beginConnect(proof)` does the link-ticket request first and returns the call that opens the provider, so a web popup can open from a fresh tap. `confirm()` re-authenticates with a linked provider and returns a `confirmationToken`. `SocialAuthResult` exposes the token and user, the 2FA challenge (`isTwoFactor`, `twoFactorToken`), `deletionCancelled`, `connectedProvider` and `confirmationToken`. Every retry mints a new PKCE pair, link ticket and proof. (`lib/src/contracts/social_driver.dart`, `lib/src/models/social_auth_result.dart`)
- **`social:install` writes the whole setup.** Flags: `--providers`, `--google-ios-client-id`, `--google-server-client-id`, `--ios-scheme`, `--android-callback`, plus the inherited `--force`, `--dry-run`, `--non-interactive` and `--no-bootstrap`. It publishes `lib/config/social_auth.dart` and registers its factory, adds `GIDClientID`, `GIDServerClientID` and the reversed client id URL scheme to `Info.plist`, writes the Sign in with Apple entitlement into every entitlements file the app target signs with, declares the `CallbackActivity` with an `autoVerify` https intent filter, writes `web/auth.html`, and, when the app lists `magic_starter`, publishes the starter bridge and registers it. Needs `fluttersdk_artisan` 0.0.18. (`lib/src/cli/commands/social_install_command.dart`, `install.yaml`, `assets/stubs/install/`)
- **`social:doctor` checks the setup and prints the backend env.** It verifies the config, the iOS keys, URL scheme and Apple entitlement in every signing file, the Android callback activity (`exported`, `taskAffinity`, `autoVerify` filter) and any other App Link filter that overlaps the callback, `web/auth.html`, and the starter bridge, warns when an iOS app offers a provider but not Apple (App Store guideline 4.8), and prints the `MAGIC_STARTER_SOCIAL_*` and `MAGIC_STARTER_APPLE_*` lines and the callback URL each provider console has to list. (`lib/src/cli/commands/social_doctor_command.dart`)
- **`SocialAuthException.code` and `statusCode`, and `SocialAuthCancelledException.superseded`.** A backend refusal is read by `code`, never by message. `superseded` is true when another flow took the browser, so the caller stays quiet. (`lib/src/exceptions/social_auth_exception.dart`)
- **An Apple icon and label in `SocialAuthButtons`, Apple first on iOS.** (`lib/src/ui/social_provider_icons.dart`, `lib/src/ui/social_auth_buttons.dart`)

### Changed

- **BREAKING: the package no longer creates a session.** Drivers answer a `SocialAuthResult`; the caller (or the magic_starter bridge) runs `Auth.login`, finishes a 2FA challenge and handles `deletionCancelled`. `SocialAuthButtons` takes a synchronous `onPressed(provider)` in place of `onAuthenticate`, so a web popup opens from the tap itself. (`lib/src/social_auth_manager.dart`, `lib/src/ui/social_auth_buttons.dart`)
- **BREAKING: Google is native on iOS and Android only, and posts its ID token to the backend.** The web signs in with Google through the browser flow. No nonce is sent for Google. The SDK is initialized once per process and signed out through `signOut()`. (`lib/src/drivers/google_driver.dart`)
- **BREAKING: config.** `social_auth.callback.ios` and `social_auth.callback.android` are new and must equal the backend's `MAGIC_STARTER_SOCIAL_IOS_REDIRECT` and `MAGIC_STARTER_SOCIAL_ANDROID_REDIRECT`. `providers.google.ios_client_id` replaces `client_id`. (`assets/stubs/install/social_auth_config.stub`)
- **BREAKING: Dart `^3.12.0`, Flutter `>=3.44.0`** (from `sign_in_with_apple` 8.2), `flutter_web_auth_2 ^5.1.0`, and `fluttersdk_artisan ^0.0.18`. New dependencies: `sign_in_with_apple ^8.2.0`, `crypto ^3.0.7`. (`pubspec.yaml`)
- **The documentation is rewritten for the new flows**, and `doc/basics/handlers.md` is replaced by `doc/basics/flows.md`. An app without `magic_starter` has to sign Google out on its own sign-out; the bridge does it for starter apps. (`README.md`, `doc/`, `CLAUDE.md`)

### Removed

- **BREAKING: `SocialToken`, `SocialAuthHandler`, `HttpSocialAuthHandler` and `SocialAuth.manager.setHandler()`.** The handler posted a provider token to `auth/social/{provider}`, which the backend has removed. (`lib/src/models/social_token.dart`, `lib/src/contracts/social_auth_handler.dart`)
- **BREAKING: `MicrosoftDriver` and `GithubDriver`.** Both providers are a `RedirectDriver` now. `getToken()` and `authenticate()` are gone from `SocialDriver`.
- **BREAKING: the config keys `endpoint`, `providers.*.client_id`, `scopes`, `tenant`, `callback_scheme` and `web_callback_url`.** The backend owns scopes, tenants and client secrets.

## [0.0.7] - 2026-09-29

### Changed

- **Every sibling floor names this batch's release.** `magic` moves `^0.0.22` to `^0.0.24` and `fluttersdk_artisan` `^0.0.16` to `^0.0.17`. The old ranges already admitted the new versions, so a fresh `pub get` resolves nothing differently; what changes is that the floors name the releases this package is verified against. magic 0.0.24 removes `MagicController.onRefreshUI` (BREAKING); this package calls it nowhere in `lib/` or `test/`, so nothing here moves with it. (`pubspec.yaml`)

## [0.0.6] - 2026-09-27

### Changed

- **Every sibling floor names this batch's release.** `magic` moves `^0.0.16` to `^0.0.22`; `fluttersdk_artisan` stays at `^0.0.16`, still the newest. The old ranges already admitted the new versions, so a fresh `pub get` resolves nothing differently; what changes is that the floor names the release this package is verified against. magic 0.0.22's BREAKING changes (`Magic.delete` disposing the notifier it removes, `MagicTest.init()` resetting the Gate and Translator, `Min`/`Max` reading a numeric string by value beside `Numeric`) touch nothing this package calls. The installation guide's requirements table, which still named `magic ^0.0.5`, now matches. (`pubspec.yaml`, `doc/getting-started/installation.md`)

## [0.0.5] - 2026-09-22

### Changed

- **Every sibling floor names this batch's release.** `magic` moves `^0.0.15` to `^0.0.16`; `fluttersdk_artisan` stays at `^0.0.16`, still the newest. The old ranges already admitted the new versions, so a fresh `pub get` resolves nothing differently; what changes is that the floors name the releases this package is verified against. magic 0.0.16 widens `file_picker` to admit 13, where `PlatformFile.length()` answers null for an unreadable file; this package does not call `Pick`. (`pubspec.yaml`)

## [0.0.4] - 2026-09-21

### Changed

- **Every sibling floor names this batch's release.** `magic` moves `^0.0.5` to `^0.0.15` and `fluttersdk_artisan` `^0.0.8` to `^0.0.16`. The old ranges already admitted the new versions, so a fresh `pub get` resolves nothing differently; what changes is that the floors name the releases this package is verified against. magic 0.0.15 is breaking in its database layer (a migration may no longer manage its own transaction, and `DB.transaction` refuses a callback that closes the transaction itself); nothing in this package calls either, so no code here changes, but an app below magic 0.0.15 no longer resolves this release. (`pubspec.yaml`)

## [0.0.3] - 2026-08-25

### Added
- **The Google driver's error-translation contract has tests, and a seam to reach it through.** `getToken`'s try/catch is the whole contract consumers code against: a provider failure becomes `SocialAuthException`, a user cancel becomes `SocialAuthCancelledException` so "backed out" can be told from "failed", and an exception that is already ours is rethrown unchanged. Nothing covered any of it, because every route into that code runs through the platform channel. `supportsNativeSignIn`, `nativeSignIn` and `ensureInitialized` are now `@visibleForTesting` members a test subclass stands in for, and `_accountToToken` is `accountToToken` for the same reason. Four tests pin the contract; two of them fail if the `await` added in #10 is removed, so the fix has a regression guard rather than only an analyzer warning. Additive: no existing call site changes. (`lib/src/drivers/google_driver.dart`, `test/drivers/google_driver_test.dart`)
- **`codecov.yml`, with patch coverage informational and project coverage still a gate.** This package is a thin wrapper over provider SDKs whose calls only exist behind a platform channel, so a one-line fix in one of those branches scores 0% patch coverage however well the surrounding behaviour is tested. That is what happened on #10. Blocking on the number pushes toward inventing a seam for every platform call, or writing assertions like "this throws without a channel" purely to colour a line green. Total coverage is the honest gate and it went 55.0% -> 57.0% with the tests above. (`codecov.yml`)

### Fixed
- **A failure inside `_accountToToken` escaped the Google driver's error translation.** `getToken`'s native branch did `return _accountToToken(account)` inside the try whose catch clauses are the whole point of the method: they turn a `GoogleSignInException` into `SocialAuthCancelledException` on a user cancel and into `SocialAuthException` otherwise. Returning the future unawaited means anything it throws is raised after the try has already completed, so those handlers never see it and the caller gets a raw exception instead of this package's contract. It is reachable: `_accountToToken` reads `account.authentication.idToken` with no guard of its own, and only its inner `authorizationForScopes` call is wrapped. Now `return await`. Surfaced by the analyzer's `unawaited_return_in_try_block`, which turned `master` red on a newer Dart than the PR that last touched the file ran against, and the warning was right. (`lib/src/drivers/google_driver.dart`)

## [0.0.2] - 2026-07-26

### Changed
- **`magic` constraint bumped to `^0.0.3` -> `^0.0.5`.** The old bound excluded every magic release since 0.0.4: under pub's `0.0.z` caret semantics `^0.0.3` means `<0.0.4`, so this plugin could not resolve alongside a consumer on current magic at all. Now tracks magic 0.0.5. No behavior change in this package.

## [0.0.1] - 2026-06-24

### 📚 Documentation
- **README**: Rewrite to match Magic ecosystem format
- **doc/ folder**: Add comprehensive documentation

## [0.0.1-alpha.1] - 2026-03-25

### ✨ Core Features
- **Laravel Socialite-style API**: `SocialAuth.driver('google').authenticate()` facade pattern
- **Google Driver**: Native Google Sign-In SDK on mobile, auth popup on web
- **Microsoft Driver**: OAuth authorization code flow via `flutter_web_auth_2`
- **GitHub Driver**: OAuth browser flow with code exchange
- **Extensible Drivers**: Register custom drivers via `SocialAuth.manager.extend()`
- **Custom Auth Handlers**: Swap backend auth with `SocialAuth.manager.setHandler()`
- **Platform Detection**: Conditional imports for iOS, Android, Web, macOS, Windows, Linux
- **SocialToken Model**: Supports both token and code-exchange authentication flows
- **SocialAuthButtons Widget**: Config-driven UI with platform filtering and loading states
- **SocialProviderIcons**: SVG icon registry with custom provider support
- **Service Provider**: Magic Framework IoC integration via `SocialAuthServiceProvider`
- **Sign Out**: Global `SocialAuth.signOut()` clears all cached driver sessions
