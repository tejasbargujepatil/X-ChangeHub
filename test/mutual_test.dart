import 'package:flutter_test/flutter_test.dart';
import 'package:xchangehub/models/user_model.dart';
import 'package:xchangehub/screens/exchange/find_matches_screen.dart';

void main() {
  test('Mutual skills rank first without duplicates or self matches', () {
    UserModel user(String id, List<String> wants) => UserModel(
      uid: id,
      username: id,
      email: '',
      fullName: id,
      createdAt: DateTime(2026),
      lastActive: DateTime(2026),
      skillsToTeach: ['Java', 'java', 'SQL'],
      skillsToLearn: wants,
    );
    final me = user('self', []);
    final results = rankPeers(me, [
      user('a', []),
      user('a', []),
      user('b', ['Sql']),
      me,
      user('c', [' JAVA ', 'SQL']),
      user('d', ['java']),
    ]);
    expect(results.map((r) => r.uid), ['c', 'b', 'd', 'a']);
    expect(mutualSkills(me, results.first), ['Java', 'SQL']);
  });
}
