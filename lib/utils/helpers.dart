import 'package:flutter/material.dart';
import '../config/app_theme.dart';

/// Kunci global agar SnackBar bisa ditampilkan dari listener Cubit di mana saja.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Menampilkan pesan SnackBar mengambang di bagian bawah layar.
void showMessage(String text, {bool isError = false}) {
  messengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? AppColors.danger : AppColors.success,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
}

/// Mengubah DateTime menjadi teks ringkas, contoh: "14 Nov 2026, 10:00".
String formatTanggal(DateTime? date) {
  if (date == null) return '-';
  const bulan = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final local = date.toLocal();
  final jam = local.hour.toString().padLeft(2, '0');
  final menit = local.minute.toString().padLeft(2, '0');
  return '${local.day} ${bulan[local.month - 1]} ${local.year}, $jam:$menit';
}
