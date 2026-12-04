import 'dart:math' as math;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Sizes every card to the tallest card at the current responsive column width.
/// Unlike fixed heights, this also accommodates wrapping and larger text sizes.
class EqualHeightCards extends MultiChildRenderObjectWidget {
  const EqualHeightCards({
    super.key,
    required super.children,
    required this.columns,
    this.spacing = 12,
  }) : assert(columns > 0),
       assert(spacing >= 0);
  final int columns;
  final double spacing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _EqualHeightCardsRender(columns, spacing);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _EqualHeightCardsRender renderObject,
  ) {
    renderObject.update(columns, spacing);
  }
}

class _CardParentData extends ContainerBoxParentData<RenderBox> {}

class _EqualHeightCardsRender extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CardParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CardParentData> {
  _EqualHeightCardsRender(this._columns, this._spacing);
  int _columns;
  double _spacing;

  void update(int columns, double spacing) {
    if (_columns == columns && _spacing == spacing) return;
    _columns = columns;
    _spacing = spacing;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CardParentData)
      child.parentData = _CardParentData();
  }

  ({double width, double height, Size size}) _measure(
    BoxConstraints constraints,
  ) {
    final columns = math.max(1, math.min(_columns, childCount));
    final width = math.max(
      0.0,
      (constraints.maxWidth - (columns - 1) * _spacing) / columns,
    );
    var height = 0.0;
    RenderBox? child = firstChild;
    while (child != null) {
      height = math.max(
        height,
        child.getDryLayout(BoxConstraints.tightFor(width: width)).height,
      );
      child = childAfter(child);
    }
    final rows = (childCount / columns).ceil();
    return (
      width: width,
      height: height,
      size: constraints.constrain(
        Size(
          constraints.maxWidth,
          rows * height + math.max(0, rows - 1) * _spacing,
        ),
      ),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _measure(constraints).size;

  @override
  void performLayout() {
    final metrics = _measure(constraints);
    size = metrics.size;
    var index = 0;
    RenderBox? child = firstChild;
    while (child != null) {
      child.layout(
        BoxConstraints.tightFor(width: metrics.width, height: metrics.height),
        parentUsesSize: true,
      );
      final data = child.parentData! as _CardParentData;
      data.offset = Offset(
        (index % _columns) * (metrics.width + _spacing),
        (index ~/ _columns) * (metrics.height + _spacing),
      );
      index++;
      child = data.nextSibling;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
