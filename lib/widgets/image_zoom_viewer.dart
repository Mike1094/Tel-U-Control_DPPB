import 'dart:io';
import 'package:flutter/material.dart';
import '../config/app_theme.dart';

File? _resolveLocalFile(File? imageFile, String? localImagePath) {
  try {
    if (imageFile != null && imageFile.existsSync()) {
      return imageFile;
    }
    if (localImagePath != null && localImagePath.isNotEmpty) {
      final file = File(localImagePath);
      if (file.existsSync()) return file;
    }
  } catch (_) {
    // Abaikan path tidak valid dan fallback ke URL/error placeholder.
  }
  return null;
}

/// Layar viewer gambar layar penuh dengan dukungan pinch-to-zoom dan ketuk 2x.
class ImageZoomViewer extends StatefulWidget {
  final String? imageUrl;
  final File? imageFile;
  final String? localImagePath;
  final String? title;
  final String? heroTag;

  const ImageZoomViewer({
    super.key,
    this.imageUrl,
    this.imageFile,
    this.localImagePath,
    this.title,
    this.heroTag,
  }) : assert(imageUrl != null || imageFile != null || localImagePath != null);

  static Future<void> showNetwork(
    BuildContext context, {
    required String imageUrl,
    String? localImagePath,
    String? title,
    String? heroTag,
  }) {
    return Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ImageZoomViewer(
          imageUrl: imageUrl,
          localImagePath: localImagePath,
          title: title,
          heroTag: heroTag,
        ),
      ),
    );
  }

  static Future<void> showFile(
    BuildContext context, {
    required File imageFile,
    String? fallbackImageUrl,
    String? title,
    String? heroTag,
  }) {
    return Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ImageZoomViewer(
          imageFile: imageFile,
          imageUrl: fallbackImageUrl,
          title: title,
          heroTag: heroTag,
        ),
      ),
    );
  }

  @override
  State<ImageZoomViewer> createState() => _ImageZoomViewerState();
}

class _ImageZoomViewerState extends State<ImageZoomViewer> {
  final TransformationController _controller = TransformationController();
  TapDownDetails? _doubleTapDetails;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTransformChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTransformChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final zoomed = (_controller.value.getMaxScaleOnAxis() - 1.0).abs() > 0.05;
    if (zoomed != _isZoomed && mounted) {
      setState(() => _isZoomed = zoomed);
    }
  }

  void _resetZoom() {
    _controller.value = Matrix4.identity();
  }

  void _handleDoubleTap() {
    if (_isZoomed) {
      _resetZoom();
      return;
    }

    final pos = _doubleTapDetails?.localPosition;
    if (pos == null) return;

    const double scale = 2.5;
    final dx = -pos.dx * (scale - 1);
    final dy = -pos.dy * (scale - 1);

    _controller.value = Matrix4.translationValues(dx, dy, 0.0)
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final localFile = _resolveLocalFile(widget.imageFile, widget.localImagePath);

    Widget buildNetworkWidget() {
      return Image.network(
        widget.imageUrl!,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        },
        errorBuilder: (_, _, _) => const _ZoomErrorPlaceholder(),
      );
    }

    Widget imageWidget;
    if (localFile != null) {
      imageWidget = Image.file(
        localFile,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) =>
            (widget.imageUrl != null && widget.imageUrl!.isNotEmpty)
                ? buildNetworkWidget()
                : const _ZoomErrorPlaceholder(),
      );
    } else if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty) {
      imageWidget = buildNetworkWidget();
    } else {
      imageWidget = const _ZoomErrorPlaceholder();
    }

    if (widget.heroTag != null) {
      imageWidget = Hero(tag: widget.heroTag!, child: imageWidget);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onDoubleTapDown: (details) => _doubleTapDetails = details,
              onDoubleTap: _handleDoubleTap,
              child: InteractiveViewer(
                transformationController: _controller,
                minScale: 0.8,
                maxScale: 5.0,
                clipBehavior: Clip.none,
                child: SizedBox.expand(child: Center(child: imageWidget)),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Tutup',
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (widget.title != null && widget.title!.isNotEmpty)
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          widget.title!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  if (_isZoomed) ...[
                    const SizedBox(width: 8),
                    Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'Reset Zoom',
                        icon: const Icon(
                          Icons.fit_screen_rounded,
                          color: Colors.white,
                        ),
                        onPressed: _resetZoom,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.pinch_rounded,
                        color: Colors.white70,
                        size: 16,
                      ),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Cubit atau ketuk 2x untuk memperbesar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomErrorPlaceholder extends StatelessWidget {
  const _ZoomErrorPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.broken_image_rounded, size: 56, color: Colors.white54),
              SizedBox(height: 10),
              Text(
                'Gagal memuat gambar',
                style: TextStyle(color: Colors.white70, fontSize: 13.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Preview gambar dengan sudut membulat yang dapat diketuk untuk membuka zoom layar penuh.
class ZoomableImagePreview extends StatelessWidget {
  final String? imageUrl;
  final File? imageFile;
  final String? localImagePath;
  final String? title;
  final String? heroTag;
  final double height;
  final double borderRadius;
  final BoxFit fit;

  const ZoomableImagePreview({
    super.key,
    this.imageUrl,
    this.imageFile,
    this.localImagePath,
    this.title,
    this.heroTag,
    this.height = 220,
    this.borderRadius = 16,
    this.fit = BoxFit.cover,
  });

  void _openViewer(BuildContext context, File? localFile) {
    if (localFile != null || (imageUrl != null && imageUrl!.isNotEmpty)) {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ImageZoomViewer(
            imageFile: localFile,
            imageUrl: imageUrl,
            localImagePath: localImagePath,
            title: title,
            heroTag: heroTag,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final localFile = _resolveLocalFile(imageFile, localImagePath);

    Widget buildNetworkWidget() {
      return Image.network(
        imageUrl!,
        width: double.infinity,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(
            height: height,
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          );
        },
        errorBuilder: (_, _, _) => _PreviewErrorBox(height: height),
      );
    }

    Widget content;
    if (localFile != null) {
      content = Image.file(
        localFile,
        width: double.infinity,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => (imageUrl != null && imageUrl!.isNotEmpty)
            ? buildNetworkWidget()
            : _PreviewErrorBox(height: height),
      );
    } else if (imageUrl != null && imageUrl!.isNotEmpty) {
      content = buildNetworkWidget();
    } else {
      return const SizedBox.shrink();
    }

    if (heroTag != null) {
      content = Hero(tag: heroTag!, child: content);
    }

    return GestureDetector(
      onTap: () => _openViewer(context, localFile),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: SizedBox(
          width: double.infinity,
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              content,
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.zoom_in_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Perbesar',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewErrorBox extends StatelessWidget {
  final double height;

  const _PreviewErrorBox({required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      color: Colors.black.withValues(alpha: 0.04),
      alignment: Alignment.center,
      child: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.broken_image_rounded,
                size: 44,
                color: AppColors.textGrey,
              ),
              SizedBox(height: 6),
              Text(
                'Ketuk untuk lihat gambar',
                style: TextStyle(color: AppColors.textGrey, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
