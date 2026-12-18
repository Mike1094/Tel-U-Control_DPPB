import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../models/gate.dart';
import '../../models/traffic_update.dart';
import '../../services/gate_service.dart';
import '../../services/traffic_service.dart';
import '../../widgets/curved_gradient_header.dart';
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
  List<Gate> _gates = [];
  Map<String, dynamic> _gateSummary = {};
  List<TrafficUpdate> _trafficUpdates = [];
  Map<String, dynamic> _trafficSummary = {};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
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
      final results = await Future.wait([
        GateService.getSummary(),
        TrafficService.getLatestSummary(),
      ]);

      final gateRes = results[0];
      final trafficRes = results[1];

      if (mounted) {
        setState(() {
          _gates = List<Gate>.from(gateRes['gates'] ?? []);
          _gateSummary = Map<String, dynamic>.from(gateRes['summary'] ?? {});
          _trafficUpdates = List<TrafficUpdate>.from(
            trafficRes['latest'] ?? [],
          );
          _trafficSummary = Map<String, dynamic>.from(
            trafficRes['summary'] ?? {},
          );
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
    final openGatesCount = _gates.where((g) => g.isOpen).length;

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
                      onTap: _loadData,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: HeaderStatBox(
                        icon: Icons.door_sliding_rounded,
                        value: '$openGatesCount/${_gates.length}',
                        label: 'Gerbang Buka',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: HeaderStatBox(
                        icon: Icons.traffic_rounded,
                        value: '${_trafficUpdates.length}',
                        label: 'Info Lalu Lintas',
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
                ? 'Memuat status gerbang & lalin...'
                : _error != null
                    ? 'Gagal terhubung ke server'
                    : '${_gates.length} gerbang · ${_trafficUpdates.length} update lalin',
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
                Tab(text: 'Pintu Gerbang'),
                Tab(text: 'Lalu Lintas'),
              ],
            ),
          ),
          Expanded(
            child: _isLoading && _gates.isEmpty && _trafficUpdates.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : _error != null &&
                        _gates.isEmpty &&
                        _trafficUpdates.isEmpty
                    ? InfoView(
                        icon: Icons.cloud_off_rounded,
                        title: 'Oops, gagal memuat status',
                        subtitle: _error!,
                        buttonText: 'Coba Lagi',
                        onPressed: _loadData,
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildGatesTab(isDark),
                          _buildTrafficTab(isDark),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildGatesTab(bool isDark) {
    if (_gates.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadData,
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
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _buildSummaryCard(
            context,
            isDark: isDark,
            title: 'Ringkasan Pintu Gerbang',
            icon: Icons.analytics_outlined,
            stats: [
              _SummaryStat('Lancar', _gateSummary['lancar'] ?? 0, AppColors.success),
              _SummaryStat('Padat', _gateSummary['padat'] ?? 0, AppColors.warning),
              _SummaryStat('Macet', _gateSummary['macet'] ?? 0, AppColors.danger),
              _SummaryStat('Tutup', _gateSummary['tutup'] ?? 0, AppColors.textGrey),
            ],
          ),
          const SizedBox(height: 16),
          ..._gates.map((gate) => _buildGateCard(context, gate, isDark)),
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

  Widget _buildTrafficTab(bool isDark) {
    if (_trafficUpdates.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadData,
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
      onRefresh: _loadData,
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
                _trafficSummary['lancar'] ?? 0,
                AppColors.success,
              ),
              _SummaryStat(
                'Padat',
                _trafficSummary['padat'] ?? 0,
                AppColors.warning,
              ),
              _SummaryStat(
                'Macet',
                _trafficSummary['macet'] ?? 0,
                AppColors.danger,
              ),
            ],
          ),
          const SizedBox(height: 16),
          ..._trafficUpdates.map(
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
          if (update.image != null && update.image!.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                update.image!,
                width: double.infinity,
                height: 160,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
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
