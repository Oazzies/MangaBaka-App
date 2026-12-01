import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Both are built; only the shown one paints, hit-tests and reaches semantics.
class FitOrElse extends MultiChildRenderObjectWidget {
  FitOrElse({super.key, required Widget child, required Widget fallback})
    : super(children: [child, fallback]);

  @override
  MultiChildRenderObjectElement createElement() => _FitOrElseElement(this);

  @override
  RenderFitOrElse createRenderObject(BuildContext context) => RenderFitOrElse();
}

class _FitOrElseElement extends MultiChildRenderObjectElement {
  _FitOrElseElement(FitOrElse super.widget);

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
