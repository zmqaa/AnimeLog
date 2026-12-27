import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/api/ai_intake.dart';

class AnimeCover extends StatefulWidget {
  final String? url;
  final CoverStore? store;
  final double width;
  final double height;
  final String? title;
  final BorderRadius borderRadius;
  final Color? backgroundColor;
  const AnimeCover({
    super.key,
    this.url,
    this.store,
    this.width = 60,
    this.height = 84,
    this.title,
    this.backgroundColor,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });
  @override
  State<AnimeCover> createState() => _AnimeCoverState();
}

class _AnimeCoverState extends State<AnimeCover> {
  static const int _maxDecodeDimension = 1600;

  Future<Uint8List?>? future;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AnimeCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.store != widget.store) _load();
  }

  void _load() {
    future = widget.url == null ? null : widget.store?.load(widget.url!);
  }

  Widget placeholder() {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surfaceContainerHigh,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            widget.width < 80 ? '暂无\n封面' : '暂无封面',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
          ),
        ),
      ),
    );
  }

  int _decodeDimension(double logicalSize, double devicePixelRatio) {
    if (!logicalSize.isFinite || logicalSize <= 0) return _maxDecodeDimension;
    final physicalSize = logicalSize * devicePixelRatio;
    if (!physicalSize.isFinite || physicalSize >= _maxDecodeDimension) {
      return _maxDecodeDimension;
    }
    final pixels = physicalSize.ceil();
    return pixels.clamp(1, _maxDecodeDimension).toInt();
  }

  Widget _image(BuildContext context, ImageProvider provider) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return Image(
      // Exact width + height would distort the decoded pixels before painting.
      image: ResizeImage(
        provider,
        width: _decodeDimension(widget.width, ratio),
        height: _decodeDimension(widget.height, ratio),
        policy: ResizeImagePolicy.fit,
      ),
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => placeholder(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.url;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: ColoredBox(
          color:
              widget.backgroundColor ??
              Theme.of(context).colorScheme.surfaceContainerHigh,
          child: url == null
              ? placeholder()
              : future == null
              ? _image(context, NetworkImage(url))
              : FutureBuilder<Uint8List?>(
                  future: future,
                  builder: (context, snapshot) {
                    final bytes = snapshot.data;
                    if (snapshot.connectionState != ConnectionState.done ||
                        bytes == null) {
                      return placeholder();
                    }
                    return _image(context, MemoryImage(bytes));
                  },
                ),
        ),
      ),
    );
  }
}
