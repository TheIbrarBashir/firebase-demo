/// Where the user currently is in the authentication flow.
enum AuthStatus {
  /// App just started; waiting for Firebase to restore the session.
  unknown,

  /// No user is signed in.
  unauthenticated,

  /// Signed in and allowed into the home screen.
  authenticated,
}
