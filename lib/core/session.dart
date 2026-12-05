/// The user who is logged in right now. Every database query uses this id,
/// so each user only ever sees their own data.
class Session {
  static int userId = 0;
}
