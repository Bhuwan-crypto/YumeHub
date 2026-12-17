import 'package:material_ui/material_ui.dart';

/// Reveal the field at full layout width, so the keyboard and hint never resize.
class ExpandingSearch extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final Widget? leading;
  final ValueChanged<String>? onChanged;
  final VoidCallback onSubmit, onClear;
  final VoidCallback? onClose;
  final int? maxLength;
  final bool openOnArrival, restoreQuery;
  const ExpandingSearch(
      {super.key,
      required this.controller,
      required this.hint,
      required this.onSubmit,
      required this.onClear,
      this.onChanged,
      this.onClose,
      this.leading,
      this.maxLength,
      this.openOnArrival = false,
      this.restoreQuery = true});
  @override
  State<ExpandingSearch> createState() => _ExpandingSearchState();
}

class _ExpandingSearchState extends State<ExpandingSearch>
    with SingleTickerProviderStateMixin {
  final focus = FocusNode();
  late final motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 310),
      reverseDuration: const Duration(milliseconds: 210));
  late final reveal = CurvedAnimation(
      parent: motion,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic);
  bool showing = false;
  @override
  void initState() {
    super.initState();
    if (widget.openOnArrival) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) open();
      });
    } else if (widget.restoreQuery && widget.controller.text.isNotEmpty) {
      showing = true;
      motion.value = 1;
    }
  }

  void open() {
    setState(() => showing = true);
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.value = 1;
    } else {
      motion.forward();
    }
    focus.requestFocus();
  }

  void clear() {
    widget.controller.clear();
    widget.onClear();
  }

  void close() {
    focus.unfocus();
    (widget.onClose ?? clear)();
    setState(() => showing = false);
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.value = 0;
    } else {
      motion.reverse();
    }
  }

  @override
  void dispose() {
    focus.dispose();
    reveal.dispose();
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final idle = Row(children: [
      Expanded(child: widget.leading ?? const SizedBox.shrink()),
      const SizedBox(width: 6),
      IconButton.filledTonal(
          tooltip: widget.hint,
          onPressed: open,
          style: IconButton.styleFrom(
              backgroundColor: c.surface,
              foregroundColor: c.primary,
              side: BorderSide(color: c.primary.withAlpha(42))),
          icon: const Icon(Icons.search_rounded))
    ]);
    final field = TextField(
        focusNode: focus,
        controller: widget.controller,
        maxLength: widget.maxLength,
        textInputAction: TextInputAction.search,
        onChanged: widget.onChanged,
        onSubmitted: (_) => widget.onSubmit(),
        decoration: InputDecoration(
            filled: true,
            fillColor: c.surface,
            counterText: '',
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
            hintText: widget.hint,
            hintStyle: TextStyle(color: c.onSurfaceVariant, fontSize: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide(color: c.primary.withAlpha(70))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide(color: c.primary, width: 1.4)),
            prefixIcon: IconButton(
                tooltip: 'Close search',
                onPressed: close,
                icon: const Icon(Icons.arrow_back_rounded)),
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: widget.controller,
                builder: (_, v, __) =>
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      if (v.text.isNotEmpty)
                        IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              clear();
                              focus.requestFocus();
                            },
                            icon: const Icon(Icons.close_rounded, size: 19)),
                      if (widget.onChanged == null)
                        IconButton(
                            tooltip: 'Submit search',
                            onPressed: widget.onSubmit,
                            icon: Icon(Icons.search_rounded, color: c.primary))
                    ]))));
    return AnimatedBuilder(
        animation: motion,
        builder: (_, __) => Stack(alignment: Alignment.centerRight, children: [
              if (!motion.isCompleted || !showing)
                IgnorePointer(
                    ignoring: showing,
                    child: Opacity(opacity: 1 - reveal.value, child: idle)),
              if (showing || !motion.isDismissed)
                IgnorePointer(
                    key: const ValueKey("expandedSearch"),
                    ignoring: !showing,
                    child: SizeTransition(
                        axis: Axis.horizontal,
                        alignment: Alignment.centerRight,
                        sizeFactor: reveal,
                        child: FadeTransition(opacity: reveal, child: field)))
            ]));
  }
}
