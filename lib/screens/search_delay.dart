import 'dart:async';

/// Keep text entry immediate while postponing expensive list filtering.
class SearchDelay {
  Timer? _pending;
  void schedule(void Function() filter) {
    cancel();
    _pending = Timer(const Duration(milliseconds: 180), filter);
  }

  void cancel() => _pending?.cancel();
}
