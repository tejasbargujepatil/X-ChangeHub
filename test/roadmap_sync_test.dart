import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xchangehub/services/growth.dart';
import 'package:xchangehub/services/roadmap_sync.dart';

class Cloud extends Growth {
  Cloud() : super(false);
  @override
  String get owner => 'a';
  @override
  bool get demo => false;
  bool online = true;
  Data? marks;
  @override
  Future<dynamic> request(
    String endpoint, [
    Data body = const {},
    String? bearer,
  ]) async {
    if (!online) throw StateError('offline');
    marks ??= Data.from(body['seed']);
    marks!.addAll(body['patch']);
    return {'marks': marks};
  }
}

void main() {
  test('seed, offline uncheck, merge, retry and protect identity', () async {
    SharedPreferences.setMockInitialValues({
      'k': <String>['1'],
    });
    final db = await SharedPreferences.getInstance();
    final cloud = Cloud();
    final sync = RoadmapSync(cloud, 'a', 'k');
    expect(await sync.update(db), {'1'});
    cloud.online = false;
    expect(await sync.update(db, id: '1', value: false), isEmpty);
    expect(sync.pending, true);
    cloud.marks!['2'] = true;
    cloud.online = true;
    expect(await RoadmapSync(cloud, 'a', 'k').update(db), {'2'});
    await RoadmapSync(cloud, 'b', 'b').update(db, id: '3', value: true);
    expect(cloud.marks, {'1': false, '2': true});
  });
}
