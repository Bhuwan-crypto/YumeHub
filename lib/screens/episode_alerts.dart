import 'dart:convert';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:material_ui/material_ui.dart';
import '../services/catalog.dart';
import 'railway.dart';

class EpisodeAlerts extends ChangeNotifier with WidgetsBindingObserver {
  EpisodeAlerts(this.owner) {
    WidgetsBinding.instance.addObserver(this);
  }
  final String owner;
  static const channel = MethodChannel('yumehub/episodes');
  Map data = const {};
  bool busy = false, failed = false, closed = false;
  int count = 0;
  int sequence = 0;
  bool get unread => data['unread'] == true;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) call('status');
  }

  @override
  void dispose() {
    closed = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static final _showId = RegExp(r'^(Anime|tv):[0-9]+$');
  void sync(List<Entry> entries) {
    final shows = [
      for (final e in entries)
        if (_showId.hasMatch(e.title.id))
          {
            'id': e.title.id,
            'name': e.title.name,
            'year': e.title.year,
            'progress': e.progress
          }
    ];
    count = shows.length;
    call('sync', {'shows': shows});
  }

  Future<void> call(String method,
      [Map<String, dynamic> extra = const {}]) async {
    if (closed) return;
    final id = ++sequence;
    try {
      final value = await channel.invokeMethod<String>(
          method, jsonEncode({'owner': owner, ...extra}));
      if (closed || id != sequence) return;
      data = jsonDecode(value!) as Map;
      failed = false;
    } catch (_) {
      if (closed || id != sequence) return;
      failed = true;
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    if (busy || closed || count == 0) return;
    busy = true;
    notifyListeners();
    await call('refresh');
    busy = false;
    if (!closed) await call('read');
  }
}

class EpisodeBell extends StatelessWidget {
  final EpisodeAlerts alerts;
  const EpisodeBell(this.alerts, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: alerts,
      builder: (context, _) => IconButton(
          tooltip: alerts.unread ? 'New episodes' : 'Notifications',
          icon: Badge(
              isLabelVisible: alerts.unread,
              backgroundColor: lilac,
              child: const Icon(Icons.notifications_none_rounded, size: 28)),
          onPressed: () async {
            await alerts.call('read');
            if (!context.mounted || alerts.closed) return;
            await Navigator.push(context,
                MaterialPageRoute<void>(builder: (_) => EpisodeInbox(alerts)));
          }));
}

class EpisodeInbox extends StatelessWidget {
  final EpisodeAlerts alerts;
  const EpisodeInbox(this.alerts, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: alerts,
      builder: (context, _) {
        final data = alerts.data;
        final enabled = data['enabled'] == true;
        final items = (data['items'] as List?) ?? const [];
        final labels = MaterialLocalizations.of(context);
        String stamp(int time) {
          final date = DateTime.fromMillisecondsSinceEpoch(time);
          return '${labels.formatMediumDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';
        }

        return Scaffold(
            appBar: AppBar(title: const Text('Notifications')),
            body: SafeArea(
                child: ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                  child: SwitchListTile(
                      activeThumbColor: Theme.of(context).colorScheme.primary,
                      title: const Text('New episode alerts'),
                      subtitle: const Text(
                          'Check your list in the background about every 3 hours when online.'),
                      value: enabled,
                      onChanged: (v) => alerts.call('enable', {'value': v}))),
              if (enabled && data['allowed'] != true)
                ListTile(
                    title:
                        const Text('Allow notifications in Android settings'),
                    trailing: const Icon(Icons.open_in_new),
                    onTap: () => alerts.call('settings')),
              space,
              Row(children: [
                const Expanded(
                    child: Text('New episodes',
                        style: TextStyle(
                            fontSize: 21, fontWeight: FontWeight.bold))),
                IconButton(
                    tooltip: 'Check now',
                    onPressed: alerts.busy || alerts.count == 0
                        ? null
                        : alerts.refresh,
                    icon: const Icon(Icons.refresh))
              ]),
              if (alerts.busy) const LinearProgressIndicator(),
              if (alerts.failed)
                const Text(
                    'Could not check alerts on this device. Please retry.'),
              if (data['partial'] == true)
                const Text('Some schedules were unavailable. Try again later.'),
              if ((data['last'] ?? 0) > 0)
                Text('Last check · ${stamp(data['last'])}',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
              if (items.isEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(children: [
                      const Icon(Icons.notifications_none_outlined,
                          size: 48, color: lilac),
                      const SizedBox(height: 12),
                      Text(
                          alerts.count == 0
                              ? 'Save an anime, TV series or K-drama from Explore to follow its episodes.'
                              : 'No new episodes yet. Only releases after you started following a show appear here.',
                          textAlign: TextAlign.center)
                    ])),
              for (final item in items)
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.play_circle_outline,
                        color: Theme.of(context).colorScheme.primary),
                    title: Text(item['name']),
                    subtitle: Text("${item['episode']}\n${stamp(item['at'])}")),
              space,
              Text(
                  '${alerts.count} catalog titles · AniList and TVmaze (CC BY-SA). Schedule matches and release times may vary. Manual entries are excluded.',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12))
            ])));
      });
}
