/// The user who is logged in right now (their Firebase Authentication uid).
/// Every Cloud Firestore path starts with users/{uid}, so each user only
/// ever sees their own data.
class Session {
  static String uid = '';

  /// Kept for older code that builds keys such as 'last_insight_<user>'.
  static String get userId => uid;
}
