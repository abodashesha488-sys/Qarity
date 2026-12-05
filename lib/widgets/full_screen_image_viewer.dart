import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/utils/app_image_cache.dart';

/// عارض صور مركزي بملء الشاشة مع دعم التكبير والتصغير (Pinch & Double-Tap)
/// والتمرير بين عدة صور عند توفرها.
class AppImageViewer extends StatefulWidget {
  const AppImageViewer({
    super.key,
    required this.urls,
    this.initialIndex = 0,
    this.title,
  });

  final List<String> urls;
  final int initialIndex;
  final String? title;

  static Future<void> show(
    BuildContext context, {
    required List<String> urls,
    int initialIndex = 0,
    String? title,
  }) async {
    final clean = urls.where((u) => u.trim().isNotEmpty).toList();
    if (clean.isEmpty) return;
    final safeIndex = initialIndex.clamp(0, clean.length - 1);
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.94),
      builder: (_) => AppImageViewer(
        urls: clean,
        initialIndex: safeIndex,
        title: title,
      ),
    );
  }

  static Future<void> showSingle(
    BuildContext context,
    String url, {
    String? title,
  }) {
    return show(context, urls: [url], title: title);
  }

  @override
  State<AppImageViewer> createState() => _AppImageViewerState();
}

class _AppImageViewerState extends State<AppImageViewer> {
  late final PageController _pageCtrl =
      PageController(initialPage: widget.initialIndex);
  late int _currentIndex = widget.initialIndex;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.urls.length;
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageCtrl,
            itemCount: total,
            onPageChanged: (i) => setState(() => _currentIndex = i),
            itemBuilder: (_, idx) => _ZoomablePage(url: widget.urls[idx]),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  IconButton.filled(
                    tooltip: 'إغلاق',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  if (widget.title != null && widget.title!.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.title!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ] else
                    const Spacer(),
                  if (total > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_currentIndex + 1} / $total',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomablePage extends StatefulWidget {
  const _ZoomablePage({required this.url});
  final String url;

  @override
  State<_ZoomablePage> createState() => _ZoomablePageState();
}

class _ZoomablePageState extends State<_ZoomablePage> {
  final TransformationController _txCtrl = TransformationController();

  @override
  void dispose() {
    _txCtrl.dispose();
    super.dispose();
  }

  void _toggleDoubleTapZoom() {
    final currentScale = _txCtrl.value.getMaxScaleOnAxis();
    if (currentScale > 1.2) {
      _txCtrl.value = Matrix4.identity();
    } else {
      _txCtrl.value = Matrix4.diagonal3Values(2.5, 2.5, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTap: _toggleDoubleTapZoom,
      child: InteractiveViewer(
        transformationController: _txCtrl,
        maxScale: 5.0,
        child: Center(
          child: CachedNetworkImage(
            cacheManager: AppImageCache.instance,
            cacheKey: AppImageCache.canonicalKey(widget.url),
            imageUrl: widget.url,
            fit: BoxFit.contain,
            placeholder: (_, __) => const Center(
              child: CircularProgressIndicator(color: Colors.white54),
            ),
            errorWidget: (_, __, ___) => const Icon(
              Icons.broken_image_outlined,
              color: Colors.white54,
              size: 52,
            ),
          ),
        ),
      ),
    );
  }
}
