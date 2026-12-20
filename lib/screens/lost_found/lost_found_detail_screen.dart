import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../cubits/lost_found_cubit.dart';
import '../../cubits/lost_found_state.dart';
import '../../models/lost_found.dart';
import '../../widgets/curved_gradient_header.dart';
import '../../widgets/image_zoom_viewer.dart';
import 'lost_found_form_screen.dart';

class LostFoundDetailScreen extends StatelessWidget {
  final LostFound item;

  const LostFoundDetailScreen({super.key, required this.item});

  Future<void> _deleteItem(BuildContext context, LostFound current) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: const Icon(
          Icons.delete_forever_rounded,
          color: AppColors.danger,
          size: 48,
        ),
        title: const Text('Hapus Data?'),
        content: Text(
          '"${current.namaBarang}" akan dihapus permanen.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && current.id != null && context.mounted) {
      final success = await context.read<LostFoundCubit>().deleteItem(
        current.id!,
      );
      if (success && context.mounted) {
        Navigator.pop(context, true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateFormat = DateFormat('dd MMMM yyyy, HH:mm');

    return BlocBuilder<LostFoundCubit, LostFoundState>(
      builder: (context, state) {
        final current = state.items.firstWhere(
          (i) => i.id != null && i.id == item.id,
          orElse: () => item,
        );

        return Scaffold(
          body: Column(
            children: [
              CurvedGradientHeader(
                padding: EdgeInsets.fromLTRB(12, topPadding + 8, 12, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        HeaderCircleButton(
                          icon: Icons.arrow_back_rounded,
                          onTap: () => Navigator.pop(context),
                        ),
                        const Spacer(),
                        HeaderCircleButton(
                          icon: Icons.edit_rounded,
                          tooltip: 'Edit Data',
                          onTap: () => Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => LostFoundFormScreen(item: current),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        HeaderCircleButton(
                          icon: Icons.delete_rounded,
                          tooltip: 'Hapus Data',
                          onTap: () => _deleteItem(context, current),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              HeaderPillBadge(
                                icon: current.isLost
                                    ? Icons.search_off_rounded
                                    : Icons.volunteer_activism_rounded,
                                text: current.isLost
                                    ? 'BARANG HILANG'
                                    : 'BARANG TEMUAN',
                              ),
                              if (current.id != null)
                                HeaderPillBadge(text: 'ID #${current.id}'),
                              if (current.status != null &&
                                  current.status!.isNotEmpty)
                                HeaderPillBadge(
                                  icon: Icons.flag_rounded,
                                  text: current.status!,
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            current.namaBarang,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 15,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  current.lokasi,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_rounded,
                                size: 14,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  current.createdAt != null
                                      ? dateFormat.format(current.createdAt!)
                                      : '-',
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (state.isSaving)
                const LinearProgressIndicator(color: AppColors.primary),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => current.id != null
                      ? context.read<LostFoundCubit>().loadItemDetail(
                          current.id!,
                        )
                      : Future<void>.value(),
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      _buildSectionCard(
                        context,
                        isDark: isDark,
                        icon: Icons.notes_rounded,
                        title: 'Deskripsi Barang',
                        child: Text(
                          current.deskripsi,
                          style: const TextStyle(fontSize: 15.5, height: 1.7),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildSectionCard(
                        context,
                        isDark: isDark,
                        icon: Icons.info_outline_rounded,
                        title: 'Informasi Barang',
                        child: Column(
                          children: [
                            _infoRow(
                              'Kategori',
                              current.isLost ? 'Barang Hilang' : 'Barang Temuan',
                            ),
                            const SizedBox(height: 10),
                            _infoRow('Lokasi', current.lokasi),
                            if (current.status != null &&
                                current.status!.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              _infoRow('Status', current.status!),
                            ],
                            if (current.linkedLostId != null) ...[
                              const SizedBox(height: 10),
                              _infoRow(
                                'ID Laporan Terkait',
                                '#${current.linkedLostId}',
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (current.hasFoto) ...[
                        const SizedBox(height: 16),
                        _buildSectionCard(
                          context,
                          isDark: isDark,
                          icon: Icons.photo_rounded,
                          title: 'Foto Barang',
                          child: ZoomableImagePreview(
                            imageUrl: current.foto,
                            localImagePath: current.localFoto,
                            title: current.namaBarang,
                            heroTag:
                                'lost-found-foto-${current.id ?? current.hashCode}',
                          ),
                        ),
                      ],
                      if (current.updatedAt != null) ...[
                        const SizedBox(height: 16),
                        Center(
                          child: Text(
                            'Terakhir diperbarui: ${dateFormat.format(current.updatedAt!)}',
                            style: const TextStyle(
                              color: AppColors.textGrey,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionCard(
    BuildContext context, {
    required bool isDark,
    required IconData icon,
    required String title,
    required Widget child,
  }) {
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
              Icon(icon, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const Divider(height: 28),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.textGrey, fontSize: 13.5),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
