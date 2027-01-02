import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xchangehub/screens/growth/practice_record.dart';
import 'package:xchangehub/screens/growth/daily_mission.dart';
import 'package:xchangehub/services/growth.dart';
import 'package:xchangehub/services/exchange_calendar.dart';

void main() {
  test('scores are isolated, bounded and never save transcript', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await PracticeRecord.save('a', 'no scores'), false);
    for (int i = 0; i < 11; i++) {
      expect(
        await PracticeRecord.save('a', 'private answer\nSKILLS|4,5,1,3,4'),
        true,
      );
    }
    expect(await PracticeRecord.read('b'), isEmpty);
    final entries = await PracticeRecord.read('a');
    expect(entries.length, 10);
    expect(entries.first.skill, 'Evidence');
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getStringList(PracticeRecord.key('a')).toString(),
      isNot(contains('private')),
    );
  });
  test('offline status excludes membership and user content', () async {
    SharedPreferences.setMockInitialValues({});
    final h = Growth(false);
    await h.rememberDay('a', {
      'date': '2027-01-01',
      'points': 20,
      'streak': 2,
      'premium': true,
      'private': 'resume',
    });
    expect(h.cachedDay!.keys.toSet(), {'date', 'points', 'streak'});
    expect(h.premium, false);
  });
  test('weekly run bridges only one rest day', () {
    expect(DailyMission.flexibleRun([true, false, true, false, true, true]), 3);
    expect(DailyMission.flexibleRun([true, false, false, true]), 1);
  });
  test('proposals preserve instants, overlap and calendar day boundaries', () {
    final time = DateTime.utc(2027, 1, 1, 23, 55);
    expect(proposedTime('${proposal(time)}\nhi')!.toUtc(), time);
    expect(proposedTime('hello'), isNull);
    expect(overlaps(time, 15, time.add(const Duration(minutes: 14)), 15), true);
    expect(
      overlaps(time, 15, time.add(const Duration(minutes: 15)), 15),
      false,
    );
    expect(
      reminder(time, 15).queryParameters['dates'],
      '20270101T235500Z/20270102T001000Z',
    );
  });
}
