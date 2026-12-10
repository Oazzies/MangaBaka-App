part of 'profile_bio.dart';

enum _Slot { content, fade, toggle }

/// Decides at layout time whether [content] is taller than [collapsedHeight], so the toggle
/// appears only when it does something, and on the very first frame.
class _BioCollapseLayout
    extends SlottedMultiChildRenderObjectWidget<_Slot, RenderBox> {
  final double collapsedHeight;
  final bool expanded;
  final Widget content;
  final Widget fade;
  final Widget toggle;

  const _BioCollapseLayout({
    required this.collapsedHeight,
    required this.expanded,
    required this.content,
    required this.fade,
    required this.toggle,
  });

  @override
  Iterable<_Slot> get slots => _Slot.values;

  @override
  Widget childForSlot(_Slot slot) => switch (slot) {
    _Slot.content => content,
    _Slot.fade => fade,
    _Slot.toggle => toggle,
  };

  @override
  _RenderBioCollapse createRenderObject(BuildContext context) =>
      _RenderBioCollapse(collapsedHeight: collapsedHeight, expanded: expanded);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBioCollapse renderObject,
  ) {
    renderObject
      ..collapsedHeight = collapsedHeight
      ..expanded = expanded;
  }
}

class _RenderBioCollapse extends RenderBox
    with SlottedContainerRenderObjectMixin<_Slot, RenderBox> {
  _RenderBioCollapse({required double collapsedHeight, required bool expanded})
    : _collapsedHeight = collapsedHeight,
      _expanded = expanded;

  double _collapsedHeight;
  bool _expanded;
  bool _overflows = false;
  double _shown = 0;

  set collapsedHeight(double value) {
    if (value == _collapsedHeight) return;
    _collapsedHeight = value;
    markNeedsLayout();
  }

  set expanded(bool value) {
    if (value == _expanded) return;
    _expanded = value;
    markNeedsLayout();
  }

  RenderBox get _content => childForSlot(_Slot.content)!;
  RenderBox get _fade => childForSlot(_Slot.fade)!;
  RenderBox get _toggle => childForSlot(_Slot.toggle)!;

  bool get _clipped => _overflows && !_expanded;

  static Offset _offsetOf(RenderBox child) =>
      (child.parentData! as BoxParentData).offset;

  static void _place(RenderBox child, Offset offset) =>
      (child.parentData! as BoxParentData).offset = offset;

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    _content.layout(BoxConstraints(maxWidth: width), parentUsesSize: true);
    _overflows = _content.size.height > _collapsedHeight;
    _shown = _clipped ? _collapsedHeight : _content.size.height;
    _place(_content, Offset.zero);

    _fade.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    _place(_fade, Offset(0, _shown - _fade.size.height));

    _toggle.layout(BoxConstraints(maxWidth: width), parentUsesSize: true);
    _place(_toggle, Offset(0, _shown));

    final height = _shown + (_overflows ? _toggle.size.height : 0);
    size = constraints.constrain(Size(width, height));
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_clipped) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & Size(size.width, _shown),
        (context, offset) => context.paintChild(_content, offset),
        oldLayer: _clip.layer,
      );
      context.paintChild(_fade, offset + _offsetOf(_fade));
    } else {
      _clip.layer = null;
      context.paintChild(_content, offset);
    }
    if (_overflows) context.paintChild(_toggle, offset + _offsetOf(_toggle));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_overflows && _hit(_toggle, result, position)) return true;
    if (position.dy > _shown) return false;
    return _hit(_content, result, position);
  }

  static bool _hit(RenderBox child, BoxHitTestResult result, Offset position) {
    return result.addWithPaintOffset(
      offset: _offsetOf(child),
      position: position,
      hitTest: (result, transformed) =>
          child.hitTest(result, position: transformed),
    );
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    visitor(_content);
    if (_overflows) visitor(_toggle);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
