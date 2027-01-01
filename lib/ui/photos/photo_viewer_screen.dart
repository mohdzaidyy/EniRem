import 'dart:io';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/photos/photos.dart';
import '../shared/shared.dart';

/// Maps a [PhotoUploadStatus] to an accessible chip tone.
EniRemStatusTone photoStatusTone(PhotoUploadStatus status) => switch (status) {
  PhotoUploadStatus.uploaded => EniRemStatusTone.success,
  PhotoUploadStatus.uploading => EniRemStatusTone.primary,
  PhotoUploadStatus.pending => EniRemStatusTone.warning,
  PhotoUploadStatus.failed => EniRemStatusTone.danger,
};

/// Human-readable label for a [PhotoType].
String photoTypeLabel(PhotoType type) => switch (type) {
  PhotoType.fabric => 'Fabric',
  PhotoType.defect => 'Defect',
  PhotoType.inspo => 'Inspiration',
  PhotoType.drawing => 'Drawing',
  PhotoType.notebook => 'Notebook page',
};

/// Renders a photo thumbnail from local disk or remote URL, with a calm
/// fallback when running in memory/headless environments.
class EniRemPhotoImage extends StatelessWidget {
  const EniRemPhotoImage({
    required this.record,
    required this.url,
    this.fit = BoxFit.cover,
    super.key,
  });

  final PhotoRecord record;
  final String url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final bool isRemote =
        url.startsWith('http://') || url.startsWith('https://');
    final bool isMemory = url.startsWith('memory://');

    if (isMemory) {
      return const _PhotoPlaceholder(label: 'Notebook photo');
    }

    final Widget fallback = const _PhotoPlaceholder(label: 'Preview unavailable');

    if (isRemote) {
      return Image.network(
        url,
        fit: fit,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    final File file = File(url);
    return Image.file(
      file,
      fit: fit,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: EniRemColors.apricotSoft,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.menu_book_rounded,
            color: EniRemColors.ink,
            size: 28,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: EniRemTypography.chip.copyWith(color: EniRemColors.ink),
          ),
        ],
      ),
    );
  }
}

/// Full-screen photo viewer showing the image, category, and upload state.
class PhotoViewerScreen extends StatelessWidget {
  const PhotoViewerScreen({
    required this.record,
    required this.photosRepository,
    this.onRetry,
    super.key,
  });

  final PhotoRecord record;
  final PhotosRepository photosRepository;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final String imageUrl = photosRepository.urlFor(record);

    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(title: Text(photoTypeLabel(record.type))),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(EniRemSpacing.screenPadding),
                  child: ClipRRect(
                    borderRadius: EniRemRadii.cardBorder,
                    child: Container(
                      decoration: BoxDecoration(
                        color: EniRemColors.surface,
                        border: Border.all(color: EniRemColors.line),
                        borderRadius: EniRemRadii.cardBorder,
                      ),
                      child: InteractiveViewer(
                        child: Center(
                          child: EniRemPhotoImage(
                            record: record,
                            url: imageUrl,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: EniRemColors.surface,
                  border: Border(top: BorderSide(color: EniRemColors.line)),
                ),
                padding: const EdgeInsets.all(EniRemSpacing.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        EniRemStatusChip(
                          label: record.statusLabel,
                          tone: photoStatusTone(record.uploadStatus),
                        ),
                        const Spacer(),
                        if (!record.isUploaded && onRetry != null)
                          EniRemSecondaryButton(
                            label: 'Retry upload',
                            icon: Icons.refresh_rounded,
                            expand: false,
                            onPressed: onRetry,
                          ),
                      ],
                    ),
                    const SizedBox(height: EniRemSpacing.sm),
                    Text(
                      record.isUploaded
                          ? 'Saved on this phone and backed up online.'
                          : 'Saved safely on this phone. Will upload automatically when online.',
                      style: EniRemTypography.secondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
