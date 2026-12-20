import 'package:flutter_bloc/flutter_bloc.dart';
import '../screens/laporan/satpam_laporan_dashboard_view.dart';

/// Mengelola filter aktif pada Dashboard SVM & SLA Satpam/Admin.
class SvmFilterCubit extends Cubit<SatpamTicketFilter> {
  SvmFilterCubit(super.initialFilter);

  void selectFilter(SatpamTicketFilter filter) => emit(filter);

  void resetForRole(SatpamTicketFilter defaultFilter) => emit(defaultFilter);
}
