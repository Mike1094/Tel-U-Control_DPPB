import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../config/app_theme.dart';
import '../../cubits/status_cubit.dart';
import '../../cubits/status_state.dart';
import '../../models/gate.dart';
import '../../models/traffic_update.dart';
import '../../widgets/curved_gradient_header.dart';
import '../../widgets/image_zoom_viewer.dart';
import '../../widgets/info_view.dart';
import '../../widgets/status_theme_bar.dart';

class StatusScreen extends StatefulWidget {
  final int initialTab; // 0 = Gates, 1 = Traffic

  const StatusScreen({super.key, this.initialTab = 0});

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final cubit = context.read<StatusCubit>();
      final st = cubit.state;
      if (st.gates.isEmpty &&
          st.trafficUpdates.isEmpty &&
          !st.isLoading &&
          !st.isSyncing &&
          st.lastSync == null) {
        cubit.loadStatus();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Color _trafficColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'lancar':
        return AppColors.success;
      case 'padat':
        return AppColors.warning;
      case 'macet':
      case 'closed':
      case 'tutup':
        return AppColors.danger;
      default:
        return AppColors.textGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocBuilder<StatusCubit, StatusState>(
      builder: (context, state) {
        final cubit = context.read<StatusCubit>();
        final gates = state.gates;
        final trafficUpdates = state.trafficUpdates;
        final openGatesCount = gates.where((g) => g.isOpen).length;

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
                                'Status Kampus',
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
                                'Kondisi pintu gerbang & lalu lintas real-time',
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
                          onTap: () => cubit.syncStatus(notify: true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: HeaderStatBox(
                            icon: Icons.door_sliding_rounded,
                            value: '$openGatesCount/${gates.length}',
                            label: 'Gerbang Buka',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: HeaderStatBox(
                            icon: Icons.traffic_rounded,
                            value: '${trafficUpdates.length}',
                            label: 'Info Lalu Lintas',
                          ),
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
                onSync: () => cubit.syncStatus(notify: true),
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
                    Tab(text: 'Pintu Gerbang'),
                    Tab(text: 'Lalu Lintas'),
                  ],
                ),
              ),
              Expanded(
                child: state.isLoading && gates.isEmpty && trafficUpdates.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      )
                    : state.errorText != null &&
                            gates.isEmpty &&
                            trafficUpdates.isEmpty
                        ? InfoView(
                            icon: Icons.cloud_off_rounded,
                            title: 'Oops, gagal memuat status',
                            subtitle: state.errorText!,
                            buttonText: 'Coba Lagi',
                            onPressed: cubit.loadStatus,
                          )
                        : TabBarView(
                            controller: _tabController,
                            children: [
                              _buildGatesTab(context, state, isDark, cubit),
                              _buildTrafficTab(context, state, isDark, cubit),
                            ],
                          ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGatesTab(
    BuildContext context,
    StatusState state,
    bool isDark,
    StatusCubit cubit,
  ) {
    if (state.gates.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => cubit.syncStatus(notify: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 40),
            InfoView(
              icon: Icons.door_front_door_outlined,
              title: 'Belum ada data gerbang',
              subtitle: 'Tarik ke bawah untuk memperbarui informasi gerbang.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => cubit.syncStatus(notify: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _buildSummaryCard(
            context,
            isDark: isDark,
            title: 'Ringkasan Pintu Gerbang',
            icon: Icons.analytics_outlined,
            stats: [
              _SummaryStat(
                'Lancar',
                state.gateSummary['lancar'] ?? 0,
                AppColors.success,
              ),
              _SummaryStat(
                'Padat',
                state.gateSummary['padat'] ?? 0,
                AppColors.warning,
              ),
              _SummaryStat(
                'Macet',
                state.gateSummary['macet'] ?? 0,
                AppColors.danger,
              ),
              _SummaryStat(
                'Tutup',
                state.gateSummary['tutup'] ?? 0,
                AppColors.textGrey,
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...state.gates.map((gate) => _buildGateCard(context, gate, isDark)),
        ],
      ),
    );
  }

  Widget _buildGateCard(BuildContext context, Gate gate, bool isDark) {
    final badgeColor = gate.isOpen
        ? _trafficColor(gate.trafficStatus)
        : AppColors.textGrey;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              gate.isOpen
                  ? Icons.meeting_room_rounded
                  : Icons.no_meeting_room_rounded,
              color: badgeColor,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gate.namaGerbang,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _StatusBadge(
                      text: gate.isOpen ? 'Buka' : 'Tutup',
                      color:
                          gate.isOpen ? AppColors.success : AppColors.textGrey,
                    ),
                    if (gate.isOpen)
                      _StatusBadge(
                        text: gate.displayStatus,
                        color: badgeColor,
                      ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: badgeColor,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrafficTab(
    BuildContext context,
    StatusState state,
    bool isDark,
    StatusCubit cubit,
  ) {
    if (state.trafficUpdates.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => cubit.syncStatus(notify: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 40),
            InfoView(
              icon: Icons.traffic_outlined,
              title: 'Belum ada info lalu lintas',
              subtitle:
                  'Tarik ke bawah untuk memperbarui kondisi lalu lintas kampus.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => cubit.syncStatus(notify: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _buildSummaryCard(
            context,
            isDark: isDark,
            title: 'Ringkasan 24 Jam Terakhir',
            icon: Icons.speed_rounded,
            stats: [
              _SummaryStat(
                'Lancar',
                state.trafficSummary['lancar'] ?? 0,
                AppColors.success,
              ),
              _SummaryStat(
                'Padat',
                state.trafficSummary['padat'] ?? 0,
                AppColors.warning,
              ),
              _SummaryStat(
                'Macet',
                state.trafficSummary['macet'] ?? 0,
                AppColors.danger,
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...state.trafficUpdates.map(
            (update) => _buildTrafficCard(context, update, isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildTrafficCard(
    BuildContext context,
    TrafficUpdate update,
    bool isDark,
  ) {
    final color = _trafficColor(update.status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.directions_car_rounded,
                  color: color,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            update.location,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _StatusBadge(
                          text: update.displayStatus,
                          color: color,
                        ),
                      ],
                    ),
                    if (update.description != null &&
                        update.description!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        update.description!,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: AppColors.textGrey,
                        ),
                      ),
                    ],
                    if (update.timeAgo.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: AppColors.textGrey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            update.timeAgo,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textGrey,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (update.hasImage) ...[
            const SizedBox(height: 12),
            ZoomableImagePreview(
              imageUrl: update.image,
              localImagePath: update.localImage,
              title: update.location,
              heroTag: 'traffic-foto-${update.id ?? update.hashCode}',
              height: 160,
              borderRadius: 14,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    BuildContext context, {
    required bool isDark,
    required String title,
    required IconData icon,
    required List<_SummaryStat> stats,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: stats.map((stat) {
              return Expanded(
                child: Container(
                  margin: EdgeInsets.only(
                    right: stat == stats.last ? 0 : 8,
                  ),
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: stat.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${stat.count}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: stat.color,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        stat.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _SummaryStat {
  final String label;
  final dynamic count;
  final Color color;

  const _SummaryStat(this.label, this.count, this.color);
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
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
