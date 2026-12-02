import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Native page dragging supplies the slide; opacity follows its actual position.
class PageFade extends StatelessWidget {
  const PageFade({
    super.key,
    required this.controller,
    required this.index,
    required this.child,
  });
  final PageController controller;
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, child) {
        final page =
            controller.hasClients && controller.position.hasContentDimensions
            ? controller.page ?? controller.initialPage.toDouble()
            : controller.initialPage.toDouble();
        return Opacity(
          opacity: reduced ? 1 : 1 - .55 * (index - page).abs().clamp(0, 1),
          child: child,
        );
      },
    );
  }
}

/// Reading cards keep their natural height while native pages follow the finger.
class ReadingPages extends StatefulWidget {
  const ReadingPages({
    super.key,
    required this.controller,
    required this.page,
    required this.children,
    required this.onPageChanged,
  });
  final PageController controller;
  final int page;
  final List<Widget> children;
  final ValueChanged<int> onPageChanged;
  @override
  State<ReadingPages> createState() => _ReadingPagesState();
}

class _ReadingPagesState extends State<ReadingPages> {
  final heights = <int, double>{};
  @override
  Widget build(BuildContext context) {
    final content = SizedBox(
      height: heights[widget.page] ?? 1,
      child: PageView.builder(
        controller: widget.controller,
        onPageChanged: widget.onPageChanged,
        itemCount: widget.children.length,
        itemBuilder: (context, index) => OverflowBox(
          minHeight: 0,
          maxHeight: double.infinity,
          alignment: Alignment.topCenter,
          child: _MeasureSize(
            onChange: (size) {
              if (mounted && heights[index] != size.height) {
                setState(() => heights[index] = size.height);
              }
            },
            child: PageFade(
              controller: widget.controller,
              index: index,
              child: widget.children[index],
            ),
          ),
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return content;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      alignment: Alignment.topCenter,
      child: content,
    );
  }
}

class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({required this.onChange, required super.child});
  final ValueChanged<Size> onChange;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _MeasureRender(onChange);
  @override
  void updateRenderObject(
    BuildContext context,
    covariant _MeasureRender renderObject,
  ) => renderObject.onChange = onChange;
}

class _MeasureRender extends RenderProxyBox {
  _MeasureRender(this.onChange);
  ValueChanged<Size> onChange;
  Size? previous;
  @override
  void performLayout() {
    super.performLayout();
    if (size == previous) return;
    previous = size;
    final measured = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChange(measured));
  }
}
