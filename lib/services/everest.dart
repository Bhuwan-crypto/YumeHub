import 'catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const camps = [
  'Base Camp',
  'Camp I',
  'Camp II',
  'Camp III',
  'Camp IV',
  'Summit'
];
// The trail starts at Base Camp. Its badge is earned at level 3.
const milestones = [3, 10, 25, 50, 75, 100];
const campXp = [500, 3000, 12000, 32000, 62000, 100000];
const rewards = [
  'Base Camp',
  'Icefall Explorer',
  'Valley Walker',
  'Lhotse Face',
  'South Col',
  'Everest Legend'
];

class Ascent {
  final int xp;
  const Ascent(this.xp);

  // Interpolate cumulative totals to keep every camp exactly on its XP target.
  int threshold(int level) {
    final end = milestones.indexWhere((l) => l >= level);
    if (end < 0) return campXp.last;
    final startLevel = end == 0 ? 1 : milestones[end - 1];
    final startXp = end == 0 ? 0 : campXp[end - 1];
    return startXp +
        (level - startLevel) *
            (campXp[end] - startXp) ~/
            (milestones[end] - startLevel);
  }

  int get level {
    int low = 1, high = 100;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (threshold(mid) <= xp) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low;
  }

  int get remaining => level == 100 ? 0 : threshold(level + 1) - xp;
  int get camp =>
      campXp.lastIndexWhere((goal) => xp >= goal).clamp(0, campXp.length - 1);
  double get fraction {
    final current = level;
    if (current == 100) return 1;
    final start = threshold(current);
    return (xp - start) / (threshold(current + 1) - start);
  }

  double get location {
    final current = camp;
    if (current == campXp.length - 1) return current.toDouble();
    final start = campXp[current];
    if (xp < start) return 0;
    return current + (xp - start) / (campXp[current + 1] - start);
  }
}

// Local projection for immediate feedback. Only the server can unlock rewards.
int projectedXp(Entry e) {
  final t = e.title;
  final count =
      e.progress.clamp(0, t.total != null && t.total! > 0 ? t.total! : 9999999);
  final done = e.status == 'Completed';
  if (t.film) return done && count > 0 ? 50 : 0;
  if (t.game) return done ? 100 : 0;
  if (t.book) return count.clamp(0, 2000) * 5;
  if (!['Anime', 'TV Series', 'K-Drama'].contains(t.kind)) return 0;
  return count.clamp(0, 1000) * 10 +
      (done && count > 0 && count >= (t.total ?? 0) ? 100 : 0);
}

class Everest extends ChangeNotifier {
  final String owner;
  Everest(this.owner);
  bool loading = false, closed = false, failed = false;
  bool get cloud => owner.startsWith('supabase.');
  Map<String, dynamic>? data;
  int get confirmed => data?['xp'] ?? 0;
  int estimate = 0;
  List<({String title, int value})> contributions = [];
  Ascent get climb => Ascent(confirmed > estimate ? confirmed : estimate);
  Set<int> get badges {
    final ids = (data?['badges'] as List?)?.whereType<int>() ?? const <int>[];
    // Older servers awarded badges sooner. Until upgraded, check confirmed XP.
    return ids
        .where((i) =>
            i >= 0 &&
            i < campXp.length &&
            (data?['curve_version'] == 2 || confirmed >= campXp[i]))
        .toSet();
  }

  bool get projected => data == null || estimate > confirmed;
  void track(List<Entry> entries) {
    if (closed) return;
    final seen = <String>{};
    contributions = [];
    estimate = 0;
    for (final e in entries) {
      if (!seen.add(e.title.id)) continue;
      final xp = projectedXp(e);
      if (xp > 0) {
        estimate += xp;
        contributions.add((title: e.title.name, value: xp));
      }
    }
    notifyListeners();
  }

  bool pending = false;
  Future<void> refresh() async {
    if (closed || !cloud) return;
    if (loading) {
      pending = true;
      return;
    }
    loading = true;
    failed = false;
    notifyListeners();
    try {
      final api = Supabase.instance.client;
      if (owner.split('.').last != api.auth.currentUser?.id)
        throw StateError('Session changed');
      final response = await api
          .rpc('everest_tracking')
          .timeout(const Duration(seconds: 10));
      if (closed || owner.split('.').last != api.auth.currentUser?.id) return;
      data = Map<String, dynamic>.from(response);
    } catch (_) {
      failed = true;
    } finally {
      loading = false;
      if (!closed) {
        notifyListeners();
        if (pending) {
          pending = false;
          refresh();
        }
      }
    }
  }

  @override
  void dispose() {
    closed = true;
    super.dispose();
  }
}
