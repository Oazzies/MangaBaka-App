import 'package:flutter/widgets.dart';

/// A [ListenableBuilder] that rebuilds only when [select] returns a new value.
///
/// [T] needs a meaningful `==`: a value, enum or record, not a list.
class SelectorBuilder<T> extends StatefulWidget {
  final Listenable listenable;
  final T Function() select;
  final Widget Function(BuildContext context, T value) builder;

  const SelectorBuilder({
    super.key,
    required this.listenable,
    required this.select,
    required this.builder,
  });

  @override
  State<SelectorBuilder<T>> createState() => _SelectorBuilderState<T>();
}

class _SelectorBuilderState<T> extends State<SelectorBuilder<T>> {
  late T _value = widget.select();

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(SelectorBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_onChanged);
      widget.listenable.addListener(_onChanged);
    }
    _value = widget.select();
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    final next = widget.select();
    if (next == _value) return;
    setState(() => _value = next);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}
