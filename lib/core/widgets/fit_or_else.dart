import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Both are built; only the shown one paints, hit-tests, takes focus and reaches semantics.
class FitOrElse extends StatefulWidget {
  final Widget child;
  final Widget fallback;

  const FitOrElse({super.key, required this.child, required this.fallback});

  @override
  State<FitOrElse> createState() => _FitOrElseState();
}

class _FitOrElseState extends State<FitOrElse> {
  bool _showsFallback = false;

  // Layout picks the branch; focus can only follow once the frame is done.
  void _onFlip(bool showsFallback) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _showsFallback != showsFallback) {
        setState(() => _showsFallback = showsFallback);
      }
    });
  }

  @override
  Widget build(BuildContext context) => _FitOrElseLayout(
    onFlip: _onFlip,
    children: [
      ExcludeFocus(excluding: _showsFallback, child: widget.child),
      ExcludeFocus(excluding: !_showsFallback, child: widget.fallback),
    ],
  );
}

class _FitOrElseLayout extends MultiChildRenderObjectWidget {
  final ValueChanged<bool> onFlip;

  const _FitOrElseLayout({required this.onFlip, super.children});

  @override
  MultiChildRenderObjectElement createElement() => _FitOrElseElement(this);

  @override
  RenderFitOrElse createRenderObject(BuildContext context) =>
      RenderFitOrElse()..onFlip = onFlip;

  @override
  void updateRenderObject(BuildContext context, RenderFitOrElse renderObject) {
    renderObject.onFlip = onFlip;
  }
}

class _FitOrElseElement extends MultiChildRenderObjectElement {
  _FitOrElseElement(_FitOrElseLayout super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final render = renderObject as RenderFitOrElse;
    if (children.length == 2) {
      visitor(render.showsFallback ? children.last : children.first);
    }
  }
}

class _FitParentData extends ContainerBoxParentData<RenderBox> {}

class RenderFitOrElse extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FitParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FitParentData> {
  bool showsFallback = false;
  ValueChanged<bool>? onFlip;

  RenderBox? get _shown => showsFallback ? lastChild : firstChild;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FitParentData) {
      child.parentData = _FitParentData();
    }
  }

  @override
  void performLayout() {
    final primary = firstChild!;
    primary.layout(
      BoxConstraints(maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    final fits = primary.size.width <= constraints.maxWidth + 0.5;
    if (fits == showsFallback) {
      showsFallback = !fits;
      markNeedsSemanticsUpdate();
      onFlip?.call(showsFallback);
    }
    // A hidden child left unlaid out stays dirty while its parents go clean, and the next markNeedsLayout asserts.
    final fallback = lastChild!;
    fallback.layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(fits ? primary.size : fallback.size);
  }

  @override
  bool paintsChild(RenderBox child) => identical(child, _shown);

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = _shown;
    if (child != null) context.paintChild(child, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _shown?.hitTest(result, position: position) ?? false;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    final child = _shown;
    if (child != null) visitor(child);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      lastChild?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      firstChild?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _shown?.getMinIntrinsicHeight(width) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _shown?.getMaxIntrinsicHeight(width) ?? 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final primary = firstChild!.getDryLayout(
      BoxConstraints(maxHeight: constraints.maxHeight),
    );
    if (primary.width <= constraints.maxWidth + 0.5) {
      return constraints.constrain(primary);
    }
    return constraints.constrain(lastChild!.getDryLayout(constraints.loosen()));
  }
}
