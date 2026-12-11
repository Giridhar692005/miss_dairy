import 'package:flutter/material.dart';
import '../models/task_item.dart';
import 'app_theme.dart';

class TaskColors {
  static const Color done = Color(0xFF5B7F4A);
  static const Color partial = Color(0xFFC98A2B);
  static const Color notDone = AppColors.red;
  static const Color pending = AppColors.line;

  static Color forStatus(String status) {
    if (status == TaskStatus.done) return done;
    if (status == TaskStatus.partial) return partial;
    if (status == TaskStatus.notDone) return notDone;
    return pending;
  }

  static Color forPercent(double percent) {
    if (percent >= 0.7) return done;
    if (percent >= 0.4) return partial;
    return notDone;
  }
}