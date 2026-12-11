import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../widgets/day_tasks_panel.dart';

class DayPlanScreen extends StatelessWidget {
  final String date;
  final String heading;

  const DayPlanScreen({super.key, required this.date, this.heading = ''});

  @override
  Widget build(BuildContext context) {
    DateTime day = DateTime.parse(date);
    String title = DateFormat('EEEE, d MMM').format(day);

    List<Widget> items = [];
    if (heading.isNotEmpty) {
      items.add(Text(heading, style: AppTheme.heading(size: 24)));
      items.add(const SizedBox(height: 12));
    }
    items.add(DayTasksPanel(date: date));

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: true,
        title: Text(title, style: AppTheme.heading(size: 20)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: items,
        ),
      ),
    );
  }
}