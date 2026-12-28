import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../config/app_theme.dart';
import '../../cubits/lost_found_cubit.dart';
import '../../cubits/lost_found_state.dart';
import '../../models/lost_found.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/image_picker_field.dart';

class LostFoundFormScreen extends StatefulWidget {
  final LostFound? item;
  final String? initialJenis; // 'hilang' or 'ditemukan'
  final int? initialLinkedLostId;

  const LostFoundFormScreen({
    super.key,
    this.item,
    this.initialJenis,
    this.initialLinkedLostId,
  });

  @override
  State<LostFoundFormScreen> createState() => _LostFoundFormScreenState();
}

class _LostFoundFormScreenState extends State<LostFoundFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _lokasiController = TextEditingController();
  final _deskripsiController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  File? _selectedImage;
  late String _jenis;
  int? _linkedLostId;

  bool get isEdit => widget.item != null;

  @override
  void initState() {
    super.initState();
    _jenis = widget.item?.jenis ?? widget.initialJenis ?? 'hilang';
    _linkedLostId = widget.item?.linkedLostId ?? widget.initialLinkedLostId;
    if (widget.item != null) {
      _namaController.text = widget.item!.namaBarang;
      _lokasiController.text = widget.item!.lokasi;
      _deskripsiController.text = widget.item!.deskripsi;
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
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

    final cubit = context.read<LostFoundCubit>();
    final item = LostFound(
      id: widget.item?.id,
      jenis: _jenis,
      namaBarang: _namaController.text.trim(),
      lokasi: _lokasiController.text.trim(),
      deskripsi: _deskripsiController.text.trim(),
      status: widget.item?.status,
      linkedLostId: _jenis == 'ditemukan' ? _linkedLostId : null,
    );

    final bool success;
    if (isEdit) {
      success = await cubit.updateItem(
        widget.item!.id!,
        item,
        fotoFile: _selectedImage,
      );
    } else {
      success = await cubit.createItem(
        item,
        fotoFile: _selectedImage,
      );
    }

    if (success && mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allItems = context.watch<LostFoundCubit>().state.items;
    final openLostItems = allItems
        .where(
          (i) => i.isLost && (i.status ?? 'open') == 'open' && i.id != null,
        )
        .toList();
    final validLinkedValue =
        openLostItems.any((i) => i.id == _linkedLostId) ? _linkedLostId : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Lost & Found' : 'Tambah Lost & Found'),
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
                        'Tips: sebutkan ciri khas barang & lokasi terakhir terlihat untuk memudahkan pencocokan.',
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
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: AppColors.softShadow(isDark),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jenis Laporan',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _JenisTile(
                            title: 'Barang Hilang',
                            icon: Icons.search_off_rounded,
                            color: AppColors.danger,
                            selected: _jenis == 'hilang',
                            onTap: () => setState(() {
                              _jenis = 'hilang';
                              _linkedLostId = null;
                            }),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _JenisTile(
                            title: 'Barang Temuan',
                            icon: Icons.volunteer_activism_rounded,
                            color: AppColors.success,
                            selected: _jenis == 'ditemukan',
                            onTap: () => setState(() => _jenis = 'ditemukan'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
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
                      controller: _namaController,
                      label: 'Nama Barang',
                      hintText: 'Contoh: Dompet Kulit Hitam',
                      icon: Icons.inventory_2_outlined,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Nama barang tidak boleh kosong';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _lokasiController,
                      label: 'Lokasi',
                      hintText: 'Contoh: Kantin Telkom / Parkiran TULT',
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
                      label: 'Deskripsi & Ciri Barang',
                      hintText: 'Jelaskan warna, isi, atau ciri khusus...',
                      icon: Icons.notes_rounded,
                      maxLines: 6,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Deskripsi tidak boleh kosong';
                        }
                        return null;
                      },
                    ),
                    if (_jenis == 'ditemukan' &&
                        !isEdit &&
                        openLostItems.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      DropdownButtonFormField<int?>(
                        initialValue: validLinkedValue,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Terkait Laporan Hilang (Opsional)',
                          prefixIcon: const Icon(Icons.link_rounded),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text(
                              '-- Tidak ditautkan --',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ...openLostItems.map(
                            (lost) => DropdownMenuItem<int?>(
                              value: lost.id,
                              child: Text(
                                '${lost.namaBarang} - ${lost.lokasi}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (val) => setState(() => _linkedLostId = val),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              BlocBuilder<LostFoundCubit, LostFoundState>(
                builder: (context, state) {
                  return ImagePickerField(
                    selectedFile: _selectedImage,
                    existingImageUrl: widget.item?.foto,
                    existingLocalImagePath: widget.item?.localFoto,
                    label: 'Foto Barang (Opsional)',
                    helperText:
                        'Unggah foto barang agar mudah dikenali pemilik maupun petugas (maks. 2 MB).',
                    previewTitle: _namaController.text.trim().isNotEmpty
                        ? _namaController.text.trim()
                        : 'Foto Barang',
                    enabled: !state.isSaving,
                    onPickCamera: () => _pickImage(ImageSource.camera),
                    onPickGallery: () => _pickImage(ImageSource.gallery),
                    onClearSelected: () =>
                        setState(() => _selectedImage = null),
                  );
                },
              ),
              const SizedBox(height: 28),
              BlocBuilder<LostFoundCubit, LostFoundState>(
                builder: (context, state) {
                  return GradientButton(
                    text: isEdit ? 'Simpan Perubahan' : 'Kirim Data',
                    icon: isEdit ? Icons.save_rounded : Icons.send_rounded,
                    isLoading: state.isSaving,
                    onPressed: _submit,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JenisTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _JenisTile({
    required this.title,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? color.withValues(alpha: 0.12)
          : Theme.of(context).scaffoldBackgroundColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? color : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: selected ? color : AppColors.textGrey),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  color: selected ? color : AppColors.textGrey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
