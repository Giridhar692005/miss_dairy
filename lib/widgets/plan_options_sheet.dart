import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class PlanOptionsSheet extends StatefulWidget {
  const PlanOptionsSheet({super.key});

  @override
  State<PlanOptionsSheet> createState() => _PlanOptionsSheetState();
}

class _PlanOptionsSheetState extends State<PlanOptionsSheet> {
  void _chooseToday() {
    Navigator.pop(context, DateTime.now());
  }

  void _chooseTomorrow() {
    Navigator.pop(context, DateTime.now().add(const Duration(days: 1)));
  }

  Future<void> _chooseCustom() async {
    DateTime now = DateTime.now();
    DateTime todayOnly = DateTime(now.year, now.month, now.day);

    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: todayOnly.add(const Duration(days: 2)),
      firstDate: todayOnly,
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (picked == null) return;
    if (!mounted) return;
    Navigator.pop(context, picked);
  }

  Widget _option(IconData icon, String title, String subtitle, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: AppColors.leather, size: 28),
      title: Text(title, style: AppTheme.heading(size: 17)),
      subtitle: Text(
        subtitle,
        style: AppTheme.handwriting(size: 15, color: AppColors.inkLight),
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Plan a day', style: AppTheme.heading(size: 20)),
          ),
          _option(Icons.today, 'Plan today', "Add to today's list", _chooseToday),
          _option(Icons.event, 'Plan tomorrow', 'Set up the next day', _chooseTomorrow),
          _option(Icons.edit_calendar, 'Pick a date', 'Any day ahead', _chooseCustom),
        ],
      ),
    );
  }
}