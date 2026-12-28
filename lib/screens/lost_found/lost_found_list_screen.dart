import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../cubits/auth_cubit.dart';
import '../../cubits/lost_found_cubit.dart';
import '../../cubits/lost_found_state.dart';
import '../../models/lost_found.dart';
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
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = ''; // '' = Semua Aktif, 'open', 'claimed', 'resolved'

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

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final cubit = context.read<LostFoundCubit>();
      final st = cubit.state;
      if (st.items.isEmpty &&
          !st.isLoading &&
          !st.isSyncing &&
          st.lastSync == null) {
        cubit.loadItems();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<LostFound> _applyFilters(List<LostFound> source, {String? jenis}) {
    final q = _searchQuery.trim().toLowerCase();
    return source.where((item) {
      if (jenis != null && item.jenis != jenis) return false;
      final st = (item.status ?? 'open').toLowerCase();
      if (_statusFilter.isEmpty) {
        if (st == 'resolved' || st == 'rejected') return false;
      } else if (st != _statusFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${item.namaBarang} ${item.lokasi} ${item.deskripsi}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _deleteItem(BuildContext context, LostFound item) async {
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
      await context.read<LostFoundCubit>().deleteItem(item.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = context.watch<AuthCubit>().state.user;

    return BlocBuilder<LostFoundCubit, LostFoundState>(
      builder: (context, state) {
        final cubit = context.read<LostFoundCubit>();
        final items = state.items;
        final lostCount = items.where((e) => e.isLost).length;
        final foundCount = items.where((e) => e.isFound).length;
        final openCount =
            items.where((e) => (e.status ?? 'open') == 'open').length;
        final claimedCount =
            items.where((e) => e.status == 'claimed').length;

        final allFiltered = _applyFilters(items);
        final lostFiltered = _applyFilters(items, jenis: 'hilang');
        final foundFiltered = _applyFilters(items, jenis: 'ditemukan');

        return Scaffold(
          body: Column(
            children: [
              CurvedGradientHeader(
                padding: EdgeInsets.fromLTRB(20, topPadding + 16, 20, 20),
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
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        HeaderCircleButton(
                          icon: Icons.refresh_rounded,
                          tooltip: 'Muat Ulang',
                          onTap: () => cubit.syncItems(notify: true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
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
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _MiniStatBadge(
                          label: 'Open: $openCount',
                          icon: Icons.lock_open_rounded,
                        ),
                        const SizedBox(width: 8),
                        _MiniStatBadge(
                          label: 'Diklaim: $claimedCount',
                          icon: Icons.verified_outlined,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              StatusThemeBar(
                isOffline: state.isOffline,
                isSyncing: state.isSyncing,
                lastSync: state.lastSync,
                onSync: () => cubit.syncItems(notify: true),
              ),
              // Pencarian & Filter Status
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: (val) => setState(() => _searchQuery = val),
                      decoration: InputDecoration(
                        hintText: 'Cari nama barang, lokasi, atau deskripsi...',
                        hintStyle: const TextStyle(fontSize: 13),
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: Theme.of(context).cardColor,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: Colors.grey.withValues(alpha: 0.2),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: Colors.grey.withValues(alpha: 0.2),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _StatusFilterChip(
                            label: 'Status Aktif',
                            selected: _statusFilter.isEmpty,
                            onTap: () => setState(() => _statusFilter = ''),
                          ),
                          const SizedBox(width: 6),
                          _StatusFilterChip(
                            label: 'Open',
                            selected: _statusFilter == 'open',
                            onTap: () => setState(() => _statusFilter = 'open'),
                          ),
                          const SizedBox(width: 6),
                          _StatusFilterChip(
                            label: 'Claimed',
                            selected: _statusFilter == 'claimed',
                            onTap: () =>
                                setState(() => _statusFilter = 'claimed'),
                          ),
                          const SizedBox(width: 6),
                          _StatusFilterChip(
                            label: 'Resolved',
                            selected: _statusFilter == 'resolved',
                            onTap: () =>
                                setState(() => _statusFilter = 'resolved'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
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
                child: state.isLoading && items.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      )
                    : state.errorText != null && items.isEmpty
                        ? InfoView(
                            icon: Icons.cloud_off_rounded,
                            title: 'Oops, gagal terhubung',
                            subtitle: state.errorText!,
                            buttonText: 'Coba Lagi',
                            onPressed: cubit.loadItems,
                          )
                        : TabBarView(
                            controller: _tabController,
                            children: [
                              _buildList(
                                context,
                                allFiltered,
                                _searchQuery.isNotEmpty ||
                                        _statusFilter.isNotEmpty
                                    ? 'Tidak ada barang sesuai filter'
                                    : 'Belum ada data Lost & Found',
                                isDark,
                                cubit,
                                currentUserId: currentUser?.id,
                                isAdmin: currentUser?.isAdmin ?? false,
                                isSatpam: currentUser?.isSatpam ?? false,
                              ),
                              _buildList(
                                context,
                                lostFiltered,
                                'Belum ada barang hilang',
                                isDark,
                                cubit,
                                currentUserId: currentUser?.id,
                                isAdmin: currentUser?.isAdmin ?? false,
                                isSatpam: currentUser?.isSatpam ?? false,
                              ),
                              _buildList(
                                context,
                                foundFiltered,
                                'Belum ada barang temuan',
                                isDark,
                                cubit,
                                currentUserId: currentUser?.id,
                                isAdmin: currentUser?.isAdmin ?? false,
                                isSatpam: currentUser?.isSatpam ?? false,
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
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const LostFoundFormScreen(),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildList(
    BuildContext context,
    List<LostFound> items,
    String emptyTitle,
    bool isDark,
    LostFoundCubit cubit, {
    int? currentUserId,
    bool isAdmin = false,
    bool isSatpam = false,
  }) {
    if (items.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => cubit.syncItems(notify: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 40),
            InfoView(
              icon: Icons.inventory_2_outlined,
              title: emptyTitle,
              subtitle: _searchQuery.isNotEmpty || _statusFilter.isNotEmpty
                  ? 'Coba ubah kata kunci pencarian atau pilih Status Aktif.'
                  : 'Tekan tombol Tambah Data di kanan bawah untuk melaporkan barang hilang atau temuan.',
            ),
          ],
        ),
      );
    }

    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => cubit.syncItems(notify: true),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = items[index];
          final jenisColor = item.isLost ? AppColors.danger : AppColors.success;
          final isOwner =
              currentUserId != null && item.userId == currentUserId;
          final canModify = currentUserId == null || isOwner || isAdmin;
          final canResolve =
              item.status != 'resolved' && (isOwner || isAdmin || isSatpam);
          final canReportFound = item.isLost &&
              (item.status ?? 'open') == 'open' &&
              currentUserId != null &&
              item.userId != currentUserId;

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
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => LostFoundDetailScreen(item: item),
                  ),
                ),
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
                                              color: item.status == 'resolved'
                                                  ? AppColors.success
                                                  : item.status == 'claimed'
                                                      ? AppColors.warning
                                                      : AppColors.info,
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
                                if (canModify || canResolve)
                                  PopupMenuButton<String>(
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(
                                      Icons.more_vert_rounded,
                                      color: AppColors.textGrey,
                                      size: 20,
                                    ),
                                    onSelected: (value) async {
                                      if (value == 'edit') {
                                        await Navigator.push<void>(
                                          context,
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                LostFoundFormScreen(item: item),
                                          ),
                                        );
                                      } else if (value == 'resolve' &&
                                          item.id != null) {
                                        await cubit.confirmReturn(item.id!);
                                      } else if (value == 'delete') {
                                        _deleteItem(context, item);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      if (canResolve)
                                        const PopupMenuItem(
                                          value: 'resolve',
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.check_circle_outline_rounded,
                                                size: 18,
                                                color: AppColors.success,
                                              ),
                                              SizedBox(width: 8),
                                              Text('Tandai Selesai'),
                                            ],
                                          ),
                                        ),
                                      if (canModify)
                                        const PopupMenuItem(
                                          value: 'edit',
                                          child: Row(
                                            children: [
                                              Icon(Icons.edit_rounded, size: 18),
                                              SizedBox(width: 8),
                                              Text('Edit'),
                                            ],
                                          ),
                                        ),
                                      if (canModify)
                                        const PopupMenuItem(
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
                                if (item.hasFoto) ...[
                                  const Icon(
                                    Icons.photo_camera_outlined,
                                    size: 16,
                                    color: AppColors.textGrey,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                _PillTag(
                                  text: 'Detail & Klaim',
                                  color: AppColors.primary,
                                ),
                                if (canReportFound && item.id != null) ...[
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => Navigator.push<void>(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => LostFoundFormScreen(
                                          initialJenis: 'ditemukan',
                                          initialLinkedLostId: item.id,
                                        ),
                                      ),
                                    ),
                                    child: const _PillTag(
                                      text: 'Temukan',
                                      color: AppColors.success,
                                    ),
                                  ),
                                ],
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

class _MiniStatBadge extends StatelessWidget {
  final String label;
  final IconData icon;

  const _MiniStatBadge({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StatusFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.bold : FontWeight.w500,
          color: selected ? Colors.white : null,
        ),
      ),
      selected: selected,
      selectedColor: AppColors.primary,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
    );
  }
}
