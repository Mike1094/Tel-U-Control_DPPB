import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../cubits/svm_filter_cubit.dart';
import '../../models/laporan.dart';
import '../../models/svm_ticket.dart';
import '../../services/svm_mock_classifier.dart';

enum SvmDashboardRole {
  satpam,
  admin,
}

enum SatpamTicketFilter {
  priority,
  critical,
  high,
  medium,
  low,
  all,
  live,
}

/// Tampilan Dashboard Statistik & Simulasi Machine Learning (TF-IDF + LinearSVC & SLA)
/// untuk role Satpam dan Admin pada menu Pelaporan Kerusakan Fasilitas.
class SatpamLaporanDashboardView extends StatefulWidget {
  final SvmDashboardRole roleMode;
  final List<Laporan> liveReports;
  final bool isLoading;
  final String? apiError;
  final Future<void> Function() onRefresh;
  final Future<void> Function(Laporan) onOpenLaporanDetail;

  const SatpamLaporanDashboardView({
    super.key,
    this.roleMode = SvmDashboardRole.satpam,
    required this.liveReports,
    required this.isLoading,
    required this.apiError,
    required this.onRefresh,
    required this.onOpenLaporanDetail,
  });

  @override
  State<SatpamLaporanDashboardView> createState() =>
      _SatpamLaporanDashboardViewState();
}

class _SatpamLaporanDashboardViewState
    extends State<SatpamLaporanDashboardView> {
  static const Color _teluRed = AppColors.primary;
  static const Color _teluRedDark = AppColors.accent;

  late final SvmFilterCubit _filterCubit;

  bool get _isAdmin => widget.roleMode == SvmDashboardRole.admin;
  SatpamTicketFilter get _defaultFilter =>
      _isAdmin ? SatpamTicketFilter.all : SatpamTicketFilter.priority;

  @override
  void initState() {
    super.initState();
    _filterCubit = SvmFilterCubit(_defaultFilter);
  }

  @override
  void didUpdateWidget(covariant SatpamLaporanDashboardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.roleMode != widget.roleMode) {
      _filterCubit.resetForRole(_defaultFilter);
    }
  }

  @override
  void dispose() {
    _filterCubit.close();
    super.dispose();
  }

  String _fmtPct(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

  Color _urgencyColor(SvmUrgency urgency) {
    switch (urgency) {
      case SvmUrgency.critical:
        return const Color(0xFFDC2626);
      case SvmUrgency.high:
        return const Color(0xFFEA580C);
      case SvmUrgency.medium:
        return const Color(0xFFD97706);
      case SvmUrgency.low:
        return const Color(0xFF2563EB);
    }
  }

  Color _categoryColor(String category) {
    switch (category) {
      case 'Kelistrikan':
        return const Color(0xFFDC2626);
      case 'AC & Pendingin Ruangan':
        return const Color(0xFF0284C7);
      case 'Sanitasi & Perpipaan Air':
        return const Color(0xFF0D9488);
      default:
        return const Color(0xFFD97706);
    }
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Kelistrikan':
        return Icons.electrical_services;
      case 'AC & Pendingin Ruangan':
        return Icons.ac_unit;
      case 'Sanitasi & Perpipaan Air':
        return Icons.water_damage;
      default:
        return Icons.handyman;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'validated':
        return Colors.blue;
      case 'in_progress':
        return Colors.indigo;
      case 'completed':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'validated':
        return 'Validated';
      case 'in_progress':
        return 'In Progress';
      case 'completed':
        return 'Completed';
      case 'rejected':
        return 'Rejected';
      default:
        return status;
    }
  }

  List<SvmTicket> _applyFilter(
    SvmDashboardDataset dataset,
    SatpamTicketFilter selectedFilter,
  ) {
    switch (selectedFilter) {
      case SatpamTicketFilter.priority:
        return dataset.priorityTickets;
      case SatpamTicketFilter.critical:
        return dataset.allTickets
            .where((t) => t.urgency == SvmUrgency.critical)
            .toList();
      case SatpamTicketFilter.high:
        return dataset.allTickets
            .where((t) => t.urgency == SvmUrgency.high)
            .toList();
      case SatpamTicketFilter.medium:
        return dataset.allTickets
            .where((t) => t.urgency == SvmUrgency.medium)
            .toList();
      case SatpamTicketFilter.low:
        return dataset.allTickets
            .where((t) => t.urgency == SvmUrgency.low)
            .toList();
      case SatpamTicketFilter.all:
        return dataset.allTickets;
      case SatpamTicketFilter.live:
        return dataset.allTickets.where((t) => t.isLive).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dataset = SvmMockClassifier.buildHybridDataset(widget.liveReports);

    return BlocProvider<SvmFilterCubit>.value(
      value: _filterCubit,
      child: BlocBuilder<SvmFilterCubit, SatpamTicketFilter>(
        builder: (context, selectedFilter) {
          final filteredTickets = _applyFilter(dataset, selectedFilter);

          return RefreshIndicator(
            onRefresh: widget.onRefresh,
            color: _teluRed,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                children: [
                  _buildRoleHeader(context, dataset, isDark),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          16,
                          16,
                          _isAdmin ? 84 : 28,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.apiError != null) ...[
                              _buildApiFallbackBanner(context, isDark),
                              const SizedBox(height: 14),
                            ],
                            if (widget.isLoading &&
                                widget.liveReports.isEmpty) ...[
                              const LinearProgressIndicator(color: _teluRed),
                              const SizedBox(height: 12),
                            ],
                            _buildReportStatsCard(context, dataset, isDark),
                            const SizedBox(height: 18),
                            _buildSectionTitle(
                              'Analisis Machine Learning (Simulasi SVM & SLA)',
                              subtitle:
                                  'Hybrid ${dataset.liveCount} laporan aktual + ${dataset.dummyCount} tiket simulasi uji',
                              isDark: isDark,
                            ),
                            const SizedBox(height: 10),
                            _buildEmergencySvmBanner(dataset),
                            const SizedBox(height: 16),
                            _buildSectionTitle(
                              'Klasifikasi Tingkat Urgensi & SLA',
                              subtitle:
                                  'Ketuk kartu untuk memfilter antrean tiket',
                              isDark: isDark,
                            ),
                            const SizedBox(height: 10),
                            _buildUrgencyGrid(dataset, isDark, selectedFilter),
                            const SizedBox(height: 16),
                            _buildCategoryDistributionCard(dataset, isDark),
                            const SizedBox(height: 18),
                            _buildSectionTitle(
                              _isAdmin
                                  ? 'Antrean Prioritas SVM & Monitoring SLA'
                                  : 'Pantauan Klasifikasi SVM & SLA Lapangan',
                              subtitle: _isAdmin
                                  ? 'Urutan tiket otomatis TF-IDF + LinearSVC beserta unit penugasan'
                                  : 'Prioritas hasil deteksi TF-IDF + LinearSVC beserta panduan Satpam',
                              isDark: isDark,
                            ),
                            const SizedBox(height: 10),
                            _buildFilterChips(dataset, isDark, selectedFilter),
                            const SizedBox(height: 12),
                            if (filteredTickets.isEmpty)
                              _buildEmptyFilteredState(isDark)
                            else
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: filteredTickets.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) => _buildTicketCard(
                                  context,
                                  filteredTickets[index],
                                  isDark,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRoleHeader(
    BuildContext context,
    SvmDashboardDataset dataset,
    bool isDark,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [_teluRedDark, Color(0xFF7F1D1D)]
              : const [_teluRed, _teluRedDark],
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _isAdmin ? Icons.admin_panel_settings : Icons.security,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isAdmin
                            ? 'Mode Monitoring Admin'
                            : 'Mode Monitoring Satpam',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Data Aktual: ${dataset.liveCount} Laporan · Simulasi SVM: ${dataset.dummyCount} Tiket',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12.5,
                        ),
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
  }

  Widget _buildApiFallbackBanner(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.amber.withValues(alpha: 0.14)
            : Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.amber.shade700 : Colors.amber.shade300,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.wifi_off,
            size: 20,
            color: isDark ? Colors.amber.shade300 : Colors.amber.shade800,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Server API tidak terjangkau — menampilkan data simulasi SVM',
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? Colors.amber.shade100 : Colors.amber.shade900,
              ),
            ),
          ),
          TextButton(
            onPressed: widget.onRefresh,
            style: TextButton.styleFrom(
              foregroundColor: _teluRed,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Coba Lagi',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportStatsCard(
    BuildContext context,
    SvmDashboardDataset dataset,
    bool isDark,
  ) {
    final counts = dataset.liveStatusCounts;
    final total = counts['total'] ?? 0;
    final rejected = counts['rejected'] ?? 0;
    final hasError = widget.apiError != null;
    final badgeColor = hasError
        ? Colors.grey
        : (isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D));

    final statItems = [
      (
        label: 'Pending',
        count: counts['pending'] ?? 0,
        color: Colors.orange,
        icon: Icons.hourglass_top,
      ),
      (
        label: 'Validated',
        count: counts['validated'] ?? 0,
        color: Colors.blue,
        icon: Icons.verified_outlined,
      ),
      (
        label: 'Proses',
        count: counts['in_progress'] ?? 0,
        color: Colors.indigo,
        icon: Icons.engineering,
      ),
      (
        label: 'Selesai',
        count: counts['completed'] ?? 0,
        color: Colors.green,
        icon: Icons.check_circle_outline,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Statistik Laporan Kerusakan',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasError
                            ? 'Gagal memuat data MySQL — cek koneksi server'
                            : 'Data Aktual Database MySQL (Terpisah dari Simulasi SVM)',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$total Aktual',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 290) {
                  return Row(
                    children: [
                      for (var i = 0; i < statItems.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _buildMiniStatusBox(
                            label: statItems[i].label,
                            count: statItems[i].count,
                            color: statItems[i].color,
                            icon: statItems[i].icon,
                          ),
                        ),
                      ],
                    ],
                  );
                }
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildMiniStatusBox(
                            label: statItems[0].label,
                            count: statItems[0].count,
                            color: statItems[0].color,
                            icon: statItems[0].icon,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildMiniStatusBox(
                            label: statItems[1].label,
                            count: statItems[1].count,
                            color: statItems[1].color,
                            icon: statItems[1].icon,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildMiniStatusBox(
                            label: statItems[2].label,
                            count: statItems[2].count,
                            color: statItems[2].color,
                            icon: statItems[2].icon,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildMiniStatusBox(
                            label: statItems[3].label,
                            count: statItems[3].count,
                            color: statItems[3].color,
                            icon: statItems[3].icon,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
            if (rejected > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Ditolak: $rejected laporan',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.red,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMiniStatusBox({
    required String label,
    required int count,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmergencySvmBanner(SvmDashboardDataset dataset) {
    final critCount = dataset.urgencyCounts[SvmUrgency.critical] ?? 0;
    final highCount = dataset.urgencyCounts[SvmUrgency.high] ?? 0;
    final summary = dataset.slaSummary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF7F1D1D),
            Color(0xFFB80024),
            Color(0xFFE4002B),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _teluRed.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isAdmin
                          ? 'Engine Klasifikasi SVM & Monitoring SLA'
                          : 'Peringatan Darurat SVM & SLA Lapangan',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isAdmin
                          ? 'Terdeteksi $critCount laporan Critical (SLA <= 4 Jam) dan $highCount laporan High (SLA <= 24 Jam) oleh model TF-IDF + LinearSVC OvR.'
                          : 'Terdeteksi $critCount laporan Critical (SLA <= 4 Jam) dan $highCount laporan High (SLA <= 24 Jam) oleh model TF-IDF + LinearSVC.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildMetricPill('Model Aktif', highlighted: true),
              _buildMetricPill('Akurasi ${_fmtPct(summary.modelAccuracy)}%'),
              _buildMetricPill('F1-Score ${_fmtPct(summary.modelF1)}%'),
              _buildMetricPill('Inferensi ${summary.avgInferenceMs} ms'),
              _buildMetricPill('SLA ${_fmtPct(summary.fulfillmentRate)}%'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricPill(String text, {bool highlighted = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: highlighted ? 0.24 : 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (highlighted) ...[
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: Color(0xFF4ADE80),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            text,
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

  Widget _buildUrgencyGrid(
    SvmDashboardDataset dataset,
    bool isDark,
    SatpamTicketFilter selectedFilter,
  ) {
    final cards = [
      (
        urgency: SvmUrgency.critical,
        filter: SatpamTicketFilter.critical,
        subtitle: 'SLA <= 4 Jam · Instan',
      ),
      (
        urgency: SvmUrgency.high,
        filter: SatpamTicketFilter.high,
        subtitle: 'SLA <= 24 Jam · Prioritas',
      ),
      (
        urgency: SvmUrgency.medium,
        filter: SatpamTicketFilter.medium,
        subtitle: 'SLA <= 48 Jam · Normal',
      ),
      (
        urgency: SvmUrgency.low,
        filter: SatpamTicketFilter.low,
        subtitle: 'SLA <= 72 Jam · Rutin',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 600) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _buildUrgencyCard(
                    urgency: cards[i].urgency,
                    count: dataset.urgencyCounts[cards[i].urgency] ?? 0,
                    subtitle: cards[i].subtitle,
                    targetFilter: cards[i].filter,
                    selectedFilter: selectedFilter,
                    isDark: isDark,
                  ),
                ),
              ],
            ],
          );
        }

        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildUrgencyCard(
                    urgency: cards[0].urgency,
                    count: dataset.urgencyCounts[cards[0].urgency] ?? 0,
                    subtitle: cards[0].subtitle,
                    targetFilter: cards[0].filter,
                    selectedFilter: selectedFilter,
                    isDark: isDark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildUrgencyCard(
                    urgency: cards[1].urgency,
                    count: dataset.urgencyCounts[cards[1].urgency] ?? 0,
                    subtitle: cards[1].subtitle,
                    targetFilter: cards[1].filter,
                    selectedFilter: selectedFilter,
                    isDark: isDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildUrgencyCard(
                    urgency: cards[2].urgency,
                    count: dataset.urgencyCounts[cards[2].urgency] ?? 0,
                    subtitle: cards[2].subtitle,
                    targetFilter: cards[2].filter,
                    selectedFilter: selectedFilter,
                    isDark: isDark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildUrgencyCard(
                    urgency: cards[3].urgency,
                    count: dataset.urgencyCounts[cards[3].urgency] ?? 0,
                    subtitle: cards[3].subtitle,
                    targetFilter: cards[3].filter,
                    selectedFilter: selectedFilter,
                    isDark: isDark,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildUrgencyCard({
    required SvmUrgency urgency,
    required int count,
    required String subtitle,
    required SatpamTicketFilter targetFilter,
    required SatpamTicketFilter selectedFilter,
    required bool isDark,
  }) {
    final color = _urgencyColor(urgency);
    final isSelected = selectedFilter == targetFilter;

    return Card(
      elevation: isSelected ? 4 : 1.5,
      margin: EdgeInsets.zero,
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isSelected
              ? color
              : color.withValues(alpha: isDark ? 0.35 : 0.22),
          width: isSelected ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          _filterCubit.selectFilter(
            selectedFilter == targetFilter ? _defaultFilter : targetFilter,
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      urgency.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      urgency.shortBadge,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryDistributionCard(
    SvmDashboardDataset dataset,
    bool isDark,
  ) {
    final total = dataset.allTickets.isEmpty ? 1 : dataset.allTickets.length;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_graph, color: _teluRed, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Distribusi Kategori Kerusakan (SVM)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < SvmMockClassifier.categories.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _buildCategoryBarRow(
                category: SvmMockClassifier.categories[i],
                count:
                    dataset.categoryCounts[SvmMockClassifier.categories[i]] ??
                        0,
                total: total,
                isDark: isDark,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryBarRow({
    required String category,
    required int count,
    required int total,
    required bool isDark,
  }) {
    final color = _categoryColor(category);
    final ratio = (count / total).clamp(0.0, 1.0);
    final pct = (ratio * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(_categoryIcon(category), size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.grey[200] : Colors.grey[800],
                ),
              ),
            ),
            Text(
              '$count tiket ($pct%)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 7,
            backgroundColor: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(
    String title, {
    String? subtitle,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFilterChips(
    SvmDashboardDataset dataset,
    bool isDark,
    SatpamTicketFilter selectedFilter,
  ) {
    final filters = [
      (
        filter: SatpamTicketFilter.priority,
        label: 'Prioritas Darurat (${dataset.priorityTickets.length})',
      ),
      (
        filter: SatpamTicketFilter.critical,
        label:
            'Critical (${dataset.urgencyCounts[SvmUrgency.critical] ?? 0})',
      ),
      (
        filter: SatpamTicketFilter.high,
        label: 'High (${dataset.urgencyCounts[SvmUrgency.high] ?? 0})',
      ),
      (
        filter: SatpamTicketFilter.medium,
        label: 'Medium (${dataset.urgencyCounts[SvmUrgency.medium] ?? 0})',
      ),
      (
        filter: SatpamTicketFilter.low,
        label: 'Low (${dataset.urgencyCounts[SvmUrgency.low] ?? 0})',
      ),
      (
        filter: SatpamTicketFilter.all,
        label: 'Semua (${dataset.allTickets.length})',
      ),
      (
        filter: SatpamTicketFilter.live,
        label: 'Aktual (${dataset.liveCount})',
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < filters.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            ChoiceChip(
              label: Text(filters[i].label),
              selected: selectedFilter == filters[i].filter,
              onSelected: (_) {
                _filterCubit.selectFilter(filters[i].filter);
              },
              selectedColor: _teluRed,
              backgroundColor: Theme.of(context).cardColor,
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selectedFilter == filters[i].filter
                    ? Colors.white
                    : (isDark ? Colors.grey[300] : Colors.grey[800]),
              ),
              side: BorderSide(
                color: selectedFilter == filters[i].filter
                    ? _teluRed
                    : (isDark ? Colors.grey.shade700 : Colors.grey.shade300),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyFilteredState(bool isDark) {
    return Card(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            children: [
              Icon(
                Icons.inbox_outlined,
                size: 42,
                color: isDark ? Colors.grey[600] : Colors.grey[400],
              ),
              const SizedBox(height: 8),
              Text(
                'Tidak ada tiket untuk filter ini.',
                style: TextStyle(
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTicketCard(
    BuildContext context,
    SvmTicket ticket,
    bool isDark,
  ) {
    final urgColor = _urgencyColor(ticket.urgency);
    final statusCol = _statusColor(ticket.status);
    final dateFmt = DateFormat('dd MMM, HH:mm');
    final sourceCol = ticket.isLive ? Colors.green : Colors.indigo;
    final barColor = ticket.status == 'completed' ? Colors.green : urgColor;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow(isDark),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
        onTap: () {
          if (ticket.sourceLaporan != null) {
            widget.onOpenLaporanDetail(ticket.sourceLaporan!);
          } else {
            _showDummyTicketSheet(context, ticket);
          }
        },
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: urgColor, width: 4.5),
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: ticket code, source badge, urgency badge
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    ticket.ticketCode,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                      color: isDark ? Colors.grey[200] : Colors.grey[900],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: sourceCol.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      ticket.sourceLabel,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: sourceCol,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: urgColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      ticket.urgency.label,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: urgColor,
                      ),
                    ),
                  ),
                  if (ticket.sourceLaporan?.foto != null &&
                      ticket.sourceLaporan!.foto!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.photo_camera_outlined,
                            size: 11.5,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'Foto',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              // Title
              Text(
                ticket.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 5),
              // Location & reporter
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      ticket.location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[400] : Colors.grey[700],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Icon(
                    Icons.person_outline,
                    size: 14,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      ticket.reporterName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Category chip + Confidence + TF-IDF Keywords
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _categoryColor(ticket.category)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _categoryIcon(ticket.category),
                          size: 13,
                          color: _categoryColor(ticket.category),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          ticket.category,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _categoryColor(ticket.category),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'Confidence: ${_fmtPct(ticket.confidence)}%',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.grey[300] : Colors.grey[700],
                    ),
                  ),
                  for (final kw in ticket.keywords.take(3))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.07)
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '#$kw',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: isDark ? Colors.grey[300] : Colors.grey[700],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              // SLA Box
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.04)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            ticket.urgency.slaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            ticket.slaRemainingLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: barColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Batas SLA: ${dateFmt.format(ticket.slaDeadline)} · ${ticket.slaState}',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (ticket.slaProgressPct / 100.0).clamp(0.0, 1.0),
                        minHeight: 5.5,
                        backgroundColor: isDark
                            ? Colors.white.withValues(alpha: 0.1)
                            : Colors.grey.shade300,
                        valueColor: AlwaysStoppedAnimation<Color>(barColor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Field instruction callout + status badge
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: urgColor.withValues(alpha: isDark ? 0.12 : 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _isAdmin
                          ? Icons.assignment_ind_outlined
                          : Icons.shield_outlined,
                      size: 16,
                      color: urgColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isAdmin ? ticket.autoAssign : ticket.fieldInstruction,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: isDark ? Colors.grey[200] : Colors.grey[800],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusCol.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _statusLabel(ticket.status),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: statusCol,
                        ),
                      ),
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
  }

  void _showDummyTicketSheet(BuildContext context, SvmTicket ticket) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final urgColor = _urgencyColor(ticket.urgency);
    final dateFmt = DateFormat('dd MMM yyyy, HH:mm');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.68,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            builder: (context, scrollController) {
              return SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade400,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Chip(
                          label: Text(ticket.ticketCode),
                          visualDensity: VisualDensity.compact,
                        ),
                        Chip(
                          label: Text(ticket.sourceLabel),
                          visualDensity: VisualDensity.compact,
                          backgroundColor: Colors.indigo.withValues(alpha: 0.14),
                          labelStyle: const TextStyle(
                            color: Colors.indigo,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Chip(
                          label: Text(ticket.urgency.label),
                          visualDensity: VisualDensity.compact,
                          backgroundColor: urgColor.withValues(alpha: 0.14),
                          labelStyle: TextStyle(
                            color: urgColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      ticket.title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ticket.description,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: isDark ? Colors.grey[300] : Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _sheetInfoRow(Icons.location_on, 'Lokasi', ticket.location),
                    _sheetInfoRow(Icons.person, 'Pelapor', ticket.reporterName),
                    _sheetInfoRow(
                      Icons.category,
                      'Kategori SVM',
                      '${ticket.category} (${_fmtPct(ticket.confidence)}%)',
                    ),
                    _sheetInfoRow(
                      Icons.assignment_ind,
                      'Auto-Assign',
                      ticket.autoAssign,
                    ),
                    _sheetInfoRow(
                      Icons.schedule,
                      'Target SLA',
                      '${ticket.urgency.slaLabel} · ${ticket.slaRemainingLabel} (Batas ${dateFmt.format(ticket.slaDeadline)})',
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Kata Kunci TF-IDF Terdeteksi',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.grey[300] : Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final kw in ticket.keywords)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _teluRed.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '#$kw',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _teluRed,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: urgColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: urgColor.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.shield, size: 18, color: urgColor),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Panduan Pengamanan Lapangan',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: urgColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ticket.fieldInstruction,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.4,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _sheetInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: _teluRed),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
