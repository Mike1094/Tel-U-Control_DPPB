import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../models/lost_found.dart';
import '../../services/lost_found_service.dart';
import '../../widgets/curved_gradient_header.dart';
import 'lost_found_form_screen.dart';

class LostFoundDetailScreen extends StatelessWidget {
  final LostFound item;

  const LostFoundDetailScreen({super.key, required this.item});

  Future<void> _deleteItem(BuildContext context) async {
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
          '"${item.namaBarang}" akan dihapus permanen.',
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

    if (confirmed == true && item.id != null && context.mounted) {
      try {
        await LostFoundService.delete(item.id!);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Data berhasil dihapus'),
              backgroundColor: AppColors.success,
            ),
          );
          Navigator.pop(context, true);
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateFormat = DateFormat('dd MMMM yyyy, HH:mm');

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
                      onTap: () async {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LostFoundFormScreen(item: item),
                          ),
                        );
                        if (result == true && context.mounted) {
                          Navigator.pop(context, true);
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    HeaderCircleButton(
                      icon: Icons.delete_rounded,
                      tooltip: 'Hapus Data',
                      onTap: () => _deleteItem(context),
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
                            icon: item.isLost
                                ? Icons.search_off_rounded
                                : Icons.volunteer_activism_rounded,
                            text: item.isLost
                                ? 'BARANG HILANG'
                                : 'BARANG TEMUAN',
                          ),
                          if (item.id != null)
                            HeaderPillBadge(text: 'ID #${item.id}'),
                          if (item.status != null && item.status!.isNotEmpty)
                            HeaderPillBadge(
                              icon: Icons.flag_rounded,
                              text: item.status!,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        item.namaBarang,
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
                              item.lokasi,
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
                              item.createdAt != null
                                  ? dateFormat.format(item.createdAt!)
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
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _buildSectionCard(
                  context,
                  isDark: isDark,
                  icon: Icons.notes_rounded,
                  title: 'Deskripsi Barang',
                  child: Text(
                    item.deskripsi,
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
                        item.isLost ? 'Barang Hilang' : 'Barang Temuan',
                      ),
                      const SizedBox(height: 10),
                      _infoRow('Lokasi', item.lokasi),
                      if (item.status != null && item.status!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _infoRow('Status', item.status!),
                      ],
                      if (item.linkedLostId != null) ...[
                        const SizedBox(height: 10),
                        _infoRow(
                          'ID Laporan Terkait',
                          '#${item.linkedLostId}',
                        ),
                      ],
                    ],
                  ),
                ),
                if (item.foto != null && item.foto!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    context,
                    isDark: isDark,
                    icon: Icons.photo_rounded,
                    title: 'Foto Barang',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.network(
                        item.foto!,
                        width: double.infinity,
                        height: 220,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return const SizedBox(
                            height: 220,
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primary,
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return const SizedBox(
                            height: 140,
                            child: Center(
                              child: Icon(
                                Icons.broken_image_rounded,
                                size: 48,
                                color: AppColors.textGrey,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                if (item.updatedAt != null) ...[
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      'Terakhir diperbarui: ${dateFormat.format(item.updatedAt!)}',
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
        ],
      ),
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
