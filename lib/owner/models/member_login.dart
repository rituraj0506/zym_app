/// What the owner passes on to a member: made by the server, shown once.
class MemberLogin {
  final String name;
  final String gymName;
  final String mobNo;
  final String password;

  const MemberLogin({
    required this.name,
    required this.gymName,
    required this.mobNo,
    required this.password,
  });

  /// From an answer's `data.login`; null if there is none (an older server).
  static MemberLogin? from(Object? answer) {
    final data = answer is Map ? answer['data'] : null;
    final l = data is Map ? data['login'] : null;
    if (l is! Map || l['password'] == null) return null;
    return MemberLogin(
      name: '${l['name'] ?? ''}',
      gymName: '${l['gymName'] ?? ''}',
      mobNo: '${l['mobNo'] ?? ''}',
      password: '${l['password']}',
    );
  }

  // The app's store link is added here once it is published (tracker, step 5.4).
  String get message =>
      'Hi $name, here is your GymFlow login${gymName.isEmpty ? '' : ' for $gymName'}.\n\n'
      'Mobile number: $mobNo\n'
      'Temporary password: $password\n\n'
      'You will choose your own password when you log in for the first time.';
}
