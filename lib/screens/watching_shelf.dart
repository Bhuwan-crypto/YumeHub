import 'package:material_ui/material_ui.dart';
import '../services/catalog.dart';

import 'title_editor.dart';

class WatchingShelf extends StatelessWidget {
  const WatchingShelf(
      {super.key,
      required this.shows,
      required this.onEdit,
      required this.onAdvance});
  final List<Entry> shows;
  final ValueChanged<Entry> onEdit, onAdvance;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // Leave a glimpse of the next poster on phones.
        const gap = 8.0;
        final width =
            ((box.maxWidth - gap * 3) / 3.1).clamp(91.0, 156.0).toDouble();
        final height = width * 1.42;
        final scale = MediaQuery.textScalerOf(context);
        return SizedBox(
            height: height + scale.scale(15) * 1.3 + scale.scale(13) * 1.3 + 26,
            child: ListView.separated(
                key: const PageStorageKey('home-watching'),
                scrollDirection: Axis.horizontal,
                itemCount: shows.length,
                separatorBuilder: (_, __) => const SizedBox(width: gap),
                itemBuilder: (context, index) {
                  final entry = shows[index];
                  final title = entry.title;
                  final canAdd = entry.progress < (title.total ?? 999999);
                  final fraction = entry.progressFraction;
                  return SizedBox(
                      key: ValueKey(title.id),
                      width: width,
                      child: InkWell(
                          onTap: () => onEdit(entry),
                          borderRadius: BorderRadius.circular(12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                    height: height,
                                    child:
                                        Stack(fit: StackFit.expand, children: [
                                      Poster(title),
                                      if (canAdd)
                                        Positioned(
                                            bottom: 0,
                                            right: 0,
                                            child: IconButton(
                                                tooltip: title.film
                                                    ? 'Mark ${title.name} watched'
                                                    : 'Add an episode of ${title.name}',
                                                onPressed: () =>
                                                    onAdvance(entry),
                                                icon: Container(
                                                    width: 26,
                                                    height: 26,
                                                    decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        color: const Color(
                                                            0xe6100b1d),
                                                        border: Border.all(
                                                            color: Theme.of(
                                                                    context)
                                                                .colorScheme
                                                                .primary,
                                                            width: 1.4)),
                                                    child: const Icon(Icons.add,
                                                        size: 19,
                                                        color: Colors.white))))
                                    ])),
                                const SizedBox(height: 5),
                                Text(title.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        height: 1.3)),
                                const SizedBox(height: 2),
                                Text(title.progressText(entry.progress),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 13,
                                        height: 1.3,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant)),
                                const SizedBox(height: 7),
                                ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                        value: fraction < 0 ? 0 : fraction,
                                        minHeight: 5,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        backgroundColor: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withAlpha(35),
                                        semanticsLabel: title.name,
                                        semanticsValue:
                                            title.progressText(entry.progress)))
                              ])));
                }));
      });
}
