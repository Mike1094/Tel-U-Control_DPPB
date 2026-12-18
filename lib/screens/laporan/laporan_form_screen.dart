import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../config/app_theme.dart';
import '../../models/laporan.dart';
import '../../services/laporan_service.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/image_picker_field.dart';

class LaporanFormScreen extends StatefulWidget {
  final Laporan? laporan;

  const LaporanFormScreen({super.key, this.laporan});

  @override
  State<LaporanFormScreen> createState() => _LaporanFormScreenState();
}

class _LaporanFormScreenState extends State<LaporanFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _judulController = TextEditingController();
  final _lokasiController = TextEditingController();
  final _deskripsiController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  File? _selectedImage;
  bool _isLoading = false;

  bool get isEdit => widget.laporan != null;

  @override
  void initState() {
    super.initState();
    if (widget.laporan != null) {
      _judulController.text = widget.laporan!.judul;
      _lokasiController.text = widget.laporan!.lokasi;
      _deskripsiController.text = widget.laporan!.deskripsi;
    }
  }

  @override
  void dispose() {
    _judulController.dispose();
    _lokasiController.dispose();
    _deskripsiController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final file = await ImagePickerField.pickImage(
      context,
      source: source,
      picker: _picker,
    );
    if (file != null && mounted) {
      setState(() => _selectedImage = file);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final laporan = Laporan(
        id: widget.laporan?.id,
        judul: _judulController.text.trim(),
        lokasi: _lokasiController.text.trim(),
        deskripsi: _deskripsiController.text.trim(),
      );

      if (isEdit) {
        await LaporanService.update(
          widget.laporan!.id!,
          laporan,
          fotoFile: _selectedImage,
        );
      } else {
        await LaporanService.create(
          laporan,
          fotoFile: _selectedImage,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEdit
                  ? 'Laporan berhasil diperbarui'
                  : 'Laporan berhasil dibuat',
            ),
            backgroundColor: AppColors.success,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Laporan' : 'Laporan Baru'),
        foregroundColor: Colors.white,
        flexibleSpace: Container(
          decoration: const BoxDecoration(gradient: AppColors.mainGradient),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.lightbulb_rounded, color: AppColors.primary),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tips: cantumkan lokasi gedung & kondisi kerusakan secara spesifik agar cepat ditindaklanjuti.',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: AppColors.softShadow(isDark),
                ),
                child: Column(
                  children: [
                    AppTextField(
                      controller: _judulController,
                      label: 'Judul Laporan',
                      hintText: 'Contoh: AC Ruang 301 Rusak',
                      icon: Icons.title_rounded,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Judul tidak boleh kosong';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _lokasiController,
                      label: 'Lokasi',
                      hintText: 'Contoh: Gedung TULT Lantai 3',
                      icon: Icons.location_on_outlined,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Lokasi tidak boleh kosong';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _deskripsiController,
                      label: 'Deskripsi',
                      hintText: 'Jelaskan detail kerusakan...',
                      icon: Icons.notes_rounded,
                      maxLines: 6,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Deskripsi tidak boleh kosong';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ImagePickerField(
                selectedFile: _selectedImage,
                existingImageUrl: widget.laporan?.foto,
                label: 'Foto Bukti Kerusakan (Opsional)',
                helperText:
                    'Unggah foto kondisi fasilitas agar petugas mudah menindaklanjuti (maks. 2 MB).',
                previewTitle: _judulController.text.trim().isNotEmpty
                    ? _judulController.text.trim()
                    : 'Foto Laporan',
                enabled: !_isLoading,
                onPickCamera: () => _pickImage(ImageSource.camera),
                onPickGallery: () => _pickImage(ImageSource.gallery),
                onClearSelected: () => setState(() => _selectedImage = null),
              ),
              const SizedBox(height: 28),
              GradientButton(
                text: isEdit ? 'Simpan Perubahan' : 'Kirim Laporan',
                icon: isEdit ? Icons.save_rounded : Icons.send_rounded,
                isLoading: _isLoading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
