import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../config/app_theme.dart';
import 'image_zoom_viewer.dart';

/// Kartu pemilih & editor foto dengan preview zoom untuk formulir laporan.
class ImagePickerField extends StatelessWidget {
  final File? selectedFile;
  final String? existingImageUrl;
  final String? existingLocalImagePath;
  final String label;
  final String helperText;
  final String? previewTitle;
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;
  final VoidCallback? onClearSelected;
  final bool enabled;

  /// Mengambil gambar dari kamera/galeri sekaligus memvalidasi ukuran <= 2 MB.
  static Future<File?> pickImage(
    BuildContext context, {
    required ImageSource source,
    ImagePicker? picker,
  }) async {
    try {
      final imagePicker = picker ?? ImagePicker();
      final picked = await imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (picked == null) return null;

      final file = File(picked.path);
      final fileSize = await file.length();
      if (fileSize > 2 * 1024 * 1024) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ukuran foto maksimal 2 MB'),
              backgroundColor: AppColors.danger,
            ),
          );
        }
        return null;
      }
      return file;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memilih gambar: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
      return null;
    }
  }

  const ImagePickerField({
    super.key,
    required this.selectedFile,
    this.existingImageUrl,
    this.existingLocalImagePath,
    required this.label,
    required this.helperText,
    this.previewTitle,
    required this.onPickCamera,
    required this.onPickGallery,
    this.onClearSelected,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasNewFile = selectedFile != null;
    bool hasExistingLocal = false;
    if (existingLocalImagePath != null && existingLocalImagePath!.isNotEmpty) {
      try {
        hasExistingLocal = File(existingLocalImagePath!).existsSync();
      } catch (_) {
        hasExistingLocal = false;
      }
    }
    final hasExisting =
        hasExistingLocal ||
        (existingImageUrl != null && existingImageUrl!.isNotEmpty);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.photo_camera_back_rounded,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              if (hasNewFile)
                const _StatusBadge(
                  text: 'Foto Baru',
                  color: AppColors.success,
                )
              else if (hasExisting)
                const _StatusBadge(
                  text: 'Foto Tersimpan',
                  color: AppColors.info,
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (hasNewFile) ...[
            Stack(
              children: [
                ZoomableImagePreview(
                  imageFile: selectedFile,
                  title: previewTitle ?? label,
                  height: 200,
                ),
                if (onClearSelected != null)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'Batalkan foto baru',
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: enabled ? onClearSelected : null,
                      ),
                    ),
                  ),
              ],
            ),
          ] else if (hasExisting) ...[
            ZoomableImagePreview(
              imageUrl: existingImageUrl,
              localImagePath: existingLocalImagePath,
              title: previewTitle ?? label,
              height: 200,
            ),
            const SizedBox(height: 8),
            const Text(
              'Pilih kamera atau galeri di bawah untuk mengganti foto.',
              style: TextStyle(color: AppColors.textGrey, fontSize: 12),
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 40,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Belum ada foto dipilih',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    helperText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textGrey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: enabled ? onPickCamera : null,
                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                  label: const Text('Kamera'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: enabled ? onPickGallery : null,
                  icon: const Icon(Icons.photo_library_rounded, size: 18),
                  label: const Text('Galeri'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _StatusBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
