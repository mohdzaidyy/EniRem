import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/photos/photos.dart';
import '../shared/shared.dart';
import 'photo_capture_models.dart';
import 'photo_viewer_screen.dart';

/// Reusable photo capture and thumbnail strip for measurements (and later orders).
/// Displays upload state clearly ("Not yet uploaded", "Uploading...", "Uploaded")
/// and opens a full-screen viewer on tap.
class PhotoAttachmentsSection extends StatefulWidget {
  const PhotoAttachmentsSection({
    required this.photosRepository,
    required this.photos,
    this.title = 'Photos',
    this.subtitle = 'Attach notebook page or reference photos.',
    this.canAdd = true,
    this.photoPicker,
    this.onAddFromSource,
    this.onRetryUpload,
    super.key,
  });

  final PhotosRepository photosRepository;
  final List<PhotoRecord> photos;
  final String title;
  final String subtitle;
  final bool canAdd;
  final PhotoPicker? photoPicker;
  final Future<void> Function(PhotoCaptureSource source)? onAddFromSource;
  final Future<void> Function()? onRetryUpload;

  @override
  State<PhotoAttachmentsSection> createState() =>
      _PhotoAttachmentsSectionState();
}

class _PhotoAttachmentsSectionState extends State<PhotoAttachmentsSection> {
  bool _capturing = false;

  Future<void> _handlePick(PhotoCaptureSource source) async {
    if (_capturing || widget.onAddFromSource == null) return;
    setState(() => _capturing = true);
    try {
      await widget.onAddFromSource!(source);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _openViewer(PhotoRecord record) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => PhotoViewerScreen(
          record: record,
          photosRepository: widget.photosRepository,
          onRetry: widget.onRetryUpload == null
              ? null
              : () => widget.onRetryUpload!(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasPending = widget.photos.any((PhotoRecord p) => !p.isUploaded);

    return EniRemCard(
      padding: const EdgeInsets.all(EniRemSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.photo_camera_outlined,
                color: EniRemColors.primary,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(widget.title, style: EniRemTypography.sectionTitle),
              ),
              if (hasPending && widget.onRetryUpload != null)
                TextButton(
                  onPressed: widget.onRetryUpload,
                  child: Text(
                    'Retry',
                    style: EniRemTypography.secondaryStrong.copyWith(
                      color: EniRemColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: EniRemSpacing.xs),
          Text(widget.subtitle, style: EniRemTypography.secondary),
          if (widget.canAdd && widget.onAddFromSource != null) ...<Widget>[
            const SizedBox(height: EniRemSpacing.md),
            Wrap(
              spacing: EniRemSpacing.sm,
              runSpacing: EniRemSpacing.sm,
              children: <Widget>[
                EniRemSecondaryButton(
                  label: _capturing ? 'Opening...' : 'Camera',
                  icon: Icons.camera_alt_outlined,
                  expand: false,
                  onPressed: _capturing
                      ? null
                      : () => _handlePick(PhotoCaptureSource.camera),
                ),
                EniRemSecondaryButton(
                  label: 'Gallery',
                  icon: Icons.photo_library_outlined,
                  expand: false,
                  onPressed: _capturing
                      ? null
                      : () => _handlePick(PhotoCaptureSource.gallery),
                ),
              ],
            ),
          ],
          if (widget.photos.isNotEmpty) ...<Widget>[
            const SizedBox(height: EniRemSpacing.md),
            Wrap(
              spacing: EniRemSpacing.sm,
              runSpacing: EniRemSpacing.sm,
              children: widget.photos
                  .map(
                    (PhotoRecord record) => _PhotoThumbnailTile(
                      record: record,
                      url: widget.photosRepository.urlFor(record),
                      onTap: () => _openViewer(record),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _PhotoThumbnailTile extends StatelessWidget {
  const _PhotoThumbnailTile({
    required this.record,
    required this.url,
    required this.onTap,
  });

  final PhotoRecord record;
  final String url;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${photoTypeLabel(record.type)}, ${record.statusLabel}',
      child: InkWell(
        onTap: onTap,
        borderRadius: EniRemRadii.inputBorder,
        child: Container(
          width: 152,
          decoration: BoxDecoration(
            color: EniRemColors.surface,
            borderRadius: EniRemRadii.inputBorder,
            border: Border.all(color: EniRemColors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                height: 108,
                child: EniRemPhotoImage(record: record, url: url),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: EniRemStatusChip(
                  label: record.statusLabel,
                  tone: photoStatusTone(record.uploadStatus),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
