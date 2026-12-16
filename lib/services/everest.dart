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
const milestones = [1, 10, 25, 50, 75, 100];
const rewards = [
  'Base Camp',
  'Icefall Explorer',
  'Valley Walker',
  'Lhotse Face',
  'South Col',
  'Everest Legend'
];

class Ascent {
  final int xp, step;
  const Ascent(this.xp, this.step);
  int threshold(int level) {
    final n = level - 1;
    return n * step + 5 * n * (n - 1) ~/ 2;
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
  int get camp => milestones.lastIndexWhere((l) => level >= l);
  double get fraction =>
      level == 100 ? 1 : (xp - threshold(level)) / (step + 5 * (level - 1));
  double get location => camp == 5
      ? 5
      : camp +
          (level + fraction - milestones[camp]) /
              (milestones[camp + 1] - milestones[camp]);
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
  Ascent get climb => Ascent(confirmed > estimate ? confirmed : estimate,
      data?['badges'] == null ? 150 : data!['step'] as int);
  Set<int> get badges =>
      (data?['badges'] as List?)?.whereType<int>().toSet() ?? <int>{};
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
