import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../models/lost_found.dart';
import '../../services/lost_found_service.dart';
import '../../widgets/curved_gradient_header.dart';
import '../../widgets/info_view.dart';
import '../../widgets/status_theme_bar.dart';
import 'lost_found_detail_screen.dart';
import 'lost_found_form_screen.dart';

class LostFoundListScreen extends StatefulWidget {
  final String? initialFilter; // 'hilang', 'ditemukan', or null

  const LostFoundListScreen({super.key, this.initialFilter});

  @override
  State<LostFoundListScreen> createState() => _LostFoundListScreenState();
}

class _LostFoundListScreenState extends State<LostFoundListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<LostFound> _items = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    int initialIndex = 0;
    if (widget.initialFilter == 'hilang') initialIndex = 1;
    if (widget.initialFilter == 'ditemukan') initialIndex = 2;
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: initialIndex,
    );
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final list = await LostFoundService.getAll();
      if (mounted) {
        setState(() {
          _items = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteItem(LostFound item) async {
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

    if (confirmed == true && item.id != null) {
      try {
        await LostFoundService.delete(item.id!);
        _loadData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Data berhasil dihapus'),
              backgroundColor: AppColors.success,
            ),
          );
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
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lostCount = _items.where((e) => e.isLost).length;
    final foundCount = _items.where((e) => e.isFound).length;

    return Scaffold(
      body: Column(
        children: [
          CurvedGradientHeader(
            padding: EdgeInsets.fromLTRB(20, topPadding + 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (Navigator.canPop(context)) ...[
                      HeaderCircleButton(
                        icon: Icons.arrow_back_rounded,
                        onTap: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 10),
                    ],
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Lost & Found',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Barang hilang & temuan di area kampus',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    HeaderCircleButton(
                      icon: Icons.refresh_rounded,
                      tooltip: 'Muat Ulang',
                      onTap: _loadData,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: HeaderStatBox(
                        icon: Icons.search_off_rounded,
                        value: '$lostCount',
                        label: 'Barang Hilang',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: HeaderStatBox(
                        icon: Icons.volunteer_activism_rounded,
                        value: '$foundCount',
                        label: 'Barang Temuan',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          StatusThemeBar(
            isOffline: _error != null,
            isSyncing: _isLoading,
            statusText: _isLoading
                ? 'Memuat data Lost & Found...'
                : _error != null
                    ? 'Gagal terhubung ke server'
                    : '${_items.length} data barang termuat',
            onSync: _loadData,
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(18),
              boxShadow: AppColors.softShadow(isDark),
            ),
            child: TabBar(
              controller: _tabController,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                gradient: AppColors.mainGradient,
                borderRadius: BorderRadius.circular(14),
              ),
              labelColor: Colors.white,
              unselectedLabelColor: AppColors.textGrey,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
              tabs: const [
                Tab(text: 'Semua'),
                Tab(text: 'Hilang'),
                Tab(text: 'Ditemukan'),
              ],
            ),
          ),
          Expanded(
            child: _isLoading && _items.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : _error != null && _items.isEmpty
                    ? InfoView(
                        icon: Icons.cloud_off_rounded,
                        title: 'Oops, gagal terhubung',
                        subtitle: _error!,
                        buttonText: 'Coba Lagi',
                        onPressed: _loadData,
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildList(_items, 'Belum ada data Lost & Found', isDark),
                          _buildList(
                            _items.where((e) => e.isLost).toList(),
                            'Belum ada barang hilang',
                            isDark,
                          ),
                          _buildList(
                            _items.where((e) => e.isFound).toList(),
                            'Belum ada barang temuan',
                            isDark,
                          ),
                        ],
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Data'),
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LostFoundFormScreen()),
          );
          if (result == true) {
            _loadData();
          }
        },
      ),
    );
  }

  Widget _buildList(
    List<LostFound> items,
    String emptyTitle,
    bool isDark,
  ) {
    if (items.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 40),
            InfoView(
              icon: Icons.inventory_2_outlined,
              title: emptyTitle,
              subtitle:
                  'Tekan tombol Tambah Data di kanan bawah untuk melaporkan barang hilang atau temuan.',
            ),
          ],
        ),
      );
    }

    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = items[index];
          final jenisColor = item.isLost ? AppColors.danger : AppColors.success;

          return Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppColors.softShadow(isDark),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () async {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => LostFoundDetailScreen(item: item),
                    ),
                  );
                  if (result == true) {
                    _loadData();
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: jenisColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          item.isLost
                              ? Icons.search_off_rounded
                              : Icons.volunteer_activism_rounded,
                          color: jenisColor,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          _PillTag(
                                            text: item.isLost
                                                ? 'HILANG'
                                                : 'DITEMUKAN',
                                            color: jenisColor,
                                          ),
                                          if (item.status != null &&
                                              item.status!.isNotEmpty)
                                            _PillTag(
                                              text: item.status!,
                                              color: AppColors.info,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item.namaBarang,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  padding: EdgeInsets.zero,
                                  icon: const Icon(
                                    Icons.more_vert_rounded,
                                    color: AppColors.textGrey,
                                    size: 20,
                                  ),
                                  onSelected: (value) async {
                                    if (value == 'edit') {
                                      final result = await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              LostFoundFormScreen(item: item),
                                        ),
                                      );
                                      if (result == true) {
                                        _loadData();
                                      }
                                    } else if (value == 'delete') {
                                      _deleteItem(item);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit_rounded, size: 18),
                                          SizedBox(width: 8),
                                          Text('Edit'),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.delete_rounded,
                                            size: 18,
                                            color: AppColors.danger,
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            'Hapus',
                                            style: TextStyle(
                                              color: AppColors.danger,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: AppColors.textGrey,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    item.lokasi,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.textGrey,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (item.deskripsi.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                item.deskripsi,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  height: 1.4,
                                  color: AppColors.textGrey,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  size: 14,
                                  color: AppColors.textGrey,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    item.createdAt != null
                                        ? dateFormat.format(item.createdAt!)
                                        : '-',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textGrey,
                                    ),
                                  ),
                                ),
                                if (item.foto != null && item.foto!.isNotEmpty)
                                  const Icon(
                                    Icons.photo_camera_outlined,
                                    size: 16,
                                    color: AppColors.textGrey,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PillTag extends StatelessWidget {
  final String text;
  final Color color;

  const _PillTag({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
