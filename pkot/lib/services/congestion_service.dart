import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'config_service.dart';
import 'notification_service.dart';

class CongestionService {
  final _cfg = ConfigService();

  /// Ví dụ raw: "07:00-09:00,17:00-19:00"
  List<({TimeOfDay start, TimeOfDay end})> _parseWindows(String raw) {
    final out = <({TimeOfDay start, TimeOfDay end})>[];
    for (final win in raw.split(',')) {
      final t = win.trim();
      if (t.isEmpty) continue;
      final parts = t.split('-');
      if (parts.length != 2) continue;
      TimeOfDay? parse(String s) {
        final p = s.split(':');
        if (p.length != 2) return null;
        final h = int.tryParse(p[0]);
        final m = int.tryParse(p[1]);
        if (h == null || m == null) return null;
        return TimeOfDay(hour: h, minute: m);
      }
      final a = parse(parts[0]);
      final b = parse(parts[1]);
      if (a != null && b != null) out.add((start: a, end: b));
    }
    return out;
  }

  /// Lên lịch thông báo DAILY tại đầu mỗi khung giờ (và tuỳ chọn: trước 10 phút)
  Future<void> scheduleRushNotificationsFromFile() async {
    final raw = await _cfg.rushHoursRaw();
    // Xoá toàn bộ lịch cũ để tránh trùng
    await NotificationService.instance.cancelAllScheduled();

    if (raw == null || raw.trim().isEmpty) return;

    final wins = _parseWindows(raw);
    int id = 1000; // base ID cho notifications
    final fmt = DateFormat('HH:mm');

    for (final w in wins) {
      // Thông báo “Bắt đầu giờ cao điểm”
      await NotificationService.instance.scheduleDaily(
        id: id++,
        timeOfDay: w.start,
        title: 'Sắp/đang giờ cao điểm',
        body: 'Khung ${fmt.format(_td2dt(w.start))}-${fmt.format(_td2dt(w.end))}. Cân nhắc tuyến thay thế.',
      );

      // (tuỳ chọn) Báo trước 10 phút
      final pre = _minusMinutes(w.start, 10);
      if (pre != null) {
        await NotificationService.instance.scheduleDaily(
          id: id++,
          timeOfDay: pre,
          title: 'Sắp tới giờ cao điểm (+10p)',
          body: 'Chuẩn bị cho khung ${fmt.format(_td2dt(w.start))}-${fmt.format(_td2dt(w.end))}.',
        );
      }
    }
  }

  // Helpers
  DateTime _td2dt(TimeOfDay t) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, t.hour, t.minute);
  }

  TimeOfDay? _minusMinutes(TimeOfDay t, int minutes) {
    final base = DateTime(2000, 1, 1, t.hour, t.minute).subtract(Duration(minutes: minutes));
    if (base.day != 1) return null; // nếu trừ về hôm trước thì bỏ
    return TimeOfDay(hour: base.hour, minute: base.minute);
  }
}
