import '../models/social_auth_result.dart';

/// A `SocialDriver` that can send the app's own sign-up fields (a referral
/// code, a campaign tag) with a sign-in.
///
/// The built-in drivers implement it. It stands beside `SocialDriver`, so a
/// driver an app wrote itself keeps compiling without it.
abstract interface class SocialSignInExtra {
  /// `SocialDriver.signIn` with [extra] in the backend request; with an empty
  /// [extra] it is `signIn`.
  ///
  /// Which request carries [extra] depends on the flow, and so does what the
  /// backend can do with it:
  ///
  /// - A native sheet (Google, Apple) posts it to
  ///   `auth/social/{provider}/token`, the request that creates a new account.
  /// - The browser flow posts it to `auth/social/exchange`. The backend has
  ///   created a new account in the provider's callback before that, so the
  ///   fields cannot shape the account's creation there. They are never put in
  ///   the redirect URL.
  ///
  /// The package's own keys (`id_token`, `nonce`, `authorization_code`,
  /// `intent`, `code`, `code_verifier`, `password`, `confirmation_token`) are
  /// dropped from [extra]. On the web the provider opens before the first
  /// `await`, as with `signIn`.
  Future<SocialAuthResult> signInWithExtra(Map<String, Object> extra);
}
