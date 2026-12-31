import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'growth.dart';

class RoadmapSync {
  RoadmapSync(this.h, this.owner, this.key);
  final Growth? h;
  final String? owner;
  final String key;
  bool get local => h == null || owner == null || h!.demo || !useSupabaseHub;
  bool pending = false;
  String get label => local
      ? 'On this device'
      : pending
      ? 'Sync pending · Retry'
      : 'Synced';
  Future<Set<String>> update(
    SharedPreferences db, {
    String? id,
    bool value = false,
  }) async {
    final cached = (db.getStringList(key) ?? []).toSet();
    final queue = '$key.pending';
    final changes = Map<String, bool>.from(
      jsonDecode(db.getString(queue) ?? '{}'),
    );
    if (id != null) changes[id] = value;
    for (final e in changes.entries) {
      if (e.value) {
        cached.add(e.key);
      } else {
        cached.remove(e.key);
      }
    }
    if (!local && id != null && !await db.setString(queue, jsonEncode(changes)))
      throw StateError('storage');
    if (id != null && !await db.setStringList(key, cached.toList()))
      throw StateError('storage');
    if (local) return cached;
    pending = true;
    try {
      if (h!.owner != owner) return cached;
      final result = await h!.request('roadmapSync', {
        'plan': sha256.convert(utf8.encode(key)).toString(),
        'seed': {for (final k in cached) k: true},
        'patch': changes,
      });
      final remote = Map<String, bool>.from(
        result['marks'],
      ).entries.where((e) => e.value).map((e) => e.key).toSet();
      if (!await db.setStringList(key, remote.toList())) return cached;
      if (changes.isNotEmpty && !await db.remove(queue)) return cached;
      pending = false;
      return remote;
    } catch (_) {
      return cached;
    }
  }
}
