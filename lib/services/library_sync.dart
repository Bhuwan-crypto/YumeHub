import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'catalog.dart';

typedef Difference = ({Entry? device, Entry? cloud});

Map<String, Entry> indexEntries(List<Entry> entries) {
  final map = {for (final e in entries) e.title.id: e};
  if (map.length != entries.length || map.containsKey('')) {
    throw const FormatException('Invalid library IDs');
  }
  return map;
}

class LibraryMerge {
  final changes = <String, Difference>{};
  final choices = <String, bool>{}; // true keeps the device copy
  final _merged = <String, Entry?>{};
  final conflicts = <String>{};
  LibraryMerge(List<Entry> base, List<Entry> device, List<Entry> cloud) {
    final previous = indexEntries(base),
        local = indexEntries(device),
        remote = indexEntries(cloud);
    for (final id in {...local.keys, ...remote.keys}) {
      final a = local[id], b = remote[id];
      _merged[id] = a;
      final left = jsonEncode(a?.toMap()), right = jsonEncode(b?.toMap());
      if (left == right) continue;
      changes[id] = (device: a, cloud: b);
      final old = jsonEncode(previous[id]?.toMap());
      if (old == left) {
        choices[id] = false;
      } else if (old == right) {
        choices[id] = true;
      } else {
        conflicts.add(id);
      }
    }
  }
  List<Entry> result() {
    for (final item in changes.entries) {
      final device = choices[item.key];
      if (device == null) throw StateError('Unresolved conflict');
      _merged[item.key] = device ? item.value.device : item.value.cloud;
    }
    return _merged.values.whereType<Entry>().toList();
  }
}

class LibrarySync {
  final Shelf shelf;
  final SupabaseClient client;
  final String uid;
  LibrarySync(this.shelf, this.client) : uid = client.auth.currentUser!.id;
  String get key => 'sync.v1.${shelf.owner}';
  void checkOwner() {
    if (client.auth.currentUser?.id != uid ||
        !shelf.owner.endsWith('.$uid') ||
        !shelf.owner.startsWith('supabase.')) {
      throw StateError('Account changed');
    }
  }

  Future<({LibraryMerge merge, int? revision})> preview(
      List<Entry> local) async {
    checkOwner();
    final prefs = await SharedPreferences.getInstance();
    final base = (jsonDecode(prefs.getString(key) ?? '[]') as List)
        .map((e) => Entry.fromMap(e))
        .toList();
    final row = await client
        .from('yume_libraries')
        .select('revision,entries')
        .eq('user_id', uid)
        .maybeSingle()
        .timeout(const Duration(seconds: 12));
    checkOwner();
    if (row == null && base.isNotEmpty)
      throw StateError('Cloud record missing');
    final cloud =
        ((row?['entries'] ?? []) as List).map((e) => Entry.fromMap(e)).toList();
    return (
      merge: LibraryMerge(base, local, cloud),
      revision: row?['revision'] as int?
    );
  }

  Future<void> commit(int? revision, List<Entry> entries) async {
    checkOwner();
    final data = entries.map((e) => e.toMap()).toList();
    final table = client.from('yume_libraries');
    final saved = await (revision == null
            ? table.insert({'user_id': uid, 'entries': data}).select('revision')
            : table
                .update({'entries': data})
                .eq('user_id', uid)
                .eq('revision', revision)
                .select('revision'))
        .maybeSingle()
        .timeout(const Duration(seconds: 15));
    if (saved == null) throw StateError('Cloud version changed');
    checkOwner();
    await shelf.write(entries);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(key, jsonEncode(data)))
      throw StateError('Sync checkpoint failed');
  }
}
