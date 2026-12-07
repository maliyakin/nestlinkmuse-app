/// Format waktu sederhana, Bahasa Indonesia, tanpa dependency tambahan.
String formatJam(DateTime dt) {
  final local = dt.toLocal();
  final jam = local.hour.toString().padLeft(2, '0');
  final menit = local.minute.toString().padLeft(2, '0');
  return '$jam:$menit';
}

String formatTanggalJam(DateTime dt) {
  final local = dt.toLocal();
  final now = DateTime.now();
  final hariIni = now.year == local.year &&
      now.month == local.month &&
      now.day == local.day;
  if (hariIni) return formatJam(local);
  return '${local.day}/${local.month}/${local.year} ${formatJam(local)}';
}

String formatTerakhirAktif(DateTime? dt) {
  if (dt == null) return 'Belum pernah aktif';
  final local = dt.toLocal();
  final diff = DateTime.now().difference(local);
  if (diff.inMinutes < 1) return 'Baru saja aktif';
  if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays < 7) return '${diff.inDays} hari lalu';
  return formatTanggalJam(local);
}
