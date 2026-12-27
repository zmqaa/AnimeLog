import 'package:flutter/material.dart';

import '../../core/api/ai_intake.dart';
import 'anime_cover.dart';

class DetailLayout extends StatelessWidget {
  final String title;
  final String? url;
  final CoverStore? covers;
  final Widget stats;
  final Widget Function(bool compact) overview;
  final Widget sections;
  const DetailLayout({
    super.key,
    required this.title,
    this.url,
    this.covers,
    required this.stats,
    required this.overview,
    required this.sections,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final wide =
          size.maxWidth >= 960 &&
          MediaQuery.textScalerOf(context).scale(14) <= 18.2;
      if (!wide) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [overview(true), stats, sections],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: (size.maxWidth * .24).clamp(210.0, 272.0),
                child: DetailPoster(title: title, url: url, covers: covers),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [overview(false), stats],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          sections,
        ],
      );
    },
  );
}

class DetailPoster extends StatelessWidget {
  final String title;
  final String? url;
  final CoverStore? covers;
  const DetailPoster({super.key, required this.title, this.url, this.covers});

  void _enlarge(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              InteractiveViewer(
                maxScale: 5,
                child: LayoutBuilder(
                  builder: (context, size) => AnimeCover(
                    title: title,
                    url: url,
                    store: covers,
                    width: size.maxWidth,
                    height: size.maxHeight,
                    borderRadius: BorderRadius.zero,
                    backgroundColor: Colors.black,
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: IconButton.filled(
                  tooltip: '关闭封面',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 5 / 7,
    child: LayoutBuilder(
      builder: (context, size) {
        final cover = AnimeCover(
          title: title,
          url: url,
          store: covers,
          width: size.maxWidth,
          height: size.maxHeight,
        );
        if (url == null) return cover;
        return Tooltip(
          message: '放大封面',
          child: InkWell(
            onTap: () => _enlarge(context),
            mouseCursor: SystemMouseCursors.zoomIn,
            child: cover,
          ),
        );
      },
    ),
  );
}
