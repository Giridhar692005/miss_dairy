import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../database/sample_data.dart';
import '../database/task_database.dart';
import '../models/task_item.dart';
import '../theme/app_theme.dart';
import '../theme/task_colors.dart';
import '../widgets/day_tasks_panel.dart';

class PlannerCalendarScreen extends StatefulWidget {
  const PlannerCalendarScreen({super.key});

  @override
  State<PlannerCalendarScreen> createState() => _PlannerCalendarScreenState();
}

class _PlannerCalendarScreenState extends State<PlannerCalendarScreen> {
  TaskDatabase taskDb = TaskDatabase();
  Map<String, DayStat> stats = {};
  DateTime focusedDay = DateTime.now();
  DateTime selectedDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    Map<String, DayStat> loaded = await taskDb.getDayStats();
    if (!mounted) return;
    setState(() {
      stats = loaded;
    });
  }

  bool _isSelected(DateTime day) {
    return isSameDay(selectedDay, day);
  }

  void _onDaySelected(DateTime selected, DateTime focused) {
    setState(() {
      selectedDay = selected;
      focusedDay = focused;
    });
  }

  void _onPageChanged(DateTime focused) {
    focusedDay = focused;
  }

  // One cell design for all days: the date number inside a ring
  // that fills up with how much of the plan was completed
  Widget _buildCell(DateTime day, bool selected) {
    String key = formatDate(day);
    String todayKey = formatDate(DateTime.now());
    bool isToday = key == todayKey;
    bool isFuture = key.compareTo(todayKey) > 0;

    DayStat? stat = stats[key];
    bool hasTasks = stat != null && stat.total > 0;

    List<Widget> layers = [];

    if (selected) {
      layers.add(
        Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(
            color: AppColors.paperDark,
            shape: BoxShape.circle,
          ),
        ),
      );
    }

    if (hasTasks && !isFuture) {
      double percent = stat.percent;
      double shown = percent;
      if (shown < 0.04) {
        shown = 0.04; // keep a tiny arc visible for 0%
      }
      layers.add(
        SizedBox(
          width: 38,
          height: 38,
          child: CircularProgressIndicator(
            value: shown,
            strokeWidth: 3.5,
            backgroundColor: AppColors.line,
            valueColor: AlwaysStoppedAnimation<Color>(TaskColors.forPercent(percent)),
          ),
        ),
      );
    } else if (isToday) {
      layers.add(
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.leather, width: 1.5),
          ),
        ),
      );
    }

    FontWeight weight = FontWeight.normal;
    Color textColor = AppColors.ink;
    if (isToday) {
      weight = FontWeight.bold;
      textColor = AppColors.leather;
    }
    layers.add(
      Text(
        '${day.day}',
        style: AppTheme.handwriting(size: 16, color: textColor, weight: weight),
      ),
    );

    if (hasTasks && isFuture) {
      layers.add(
        Positioned(
          bottom: 3,
          child: Container(
            width: 5,
            height: 5,
            decoration: const BoxDecoration(
              color: AppColors.leather,
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
    }

    return Center(
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(alignment: Alignment.center, children: layers),
      ),
    );
  }

  Widget _buildDefaultCell(BuildContext context, DateTime day, DateTime focused) {
    return _buildCell(day, false);
  }

  Widget _buildTodayCell(BuildContext context, DateTime day, DateTime focused) {
    return _buildCell(day, false);
  }

  Widget _buildSelectedCell(BuildContext context, DateTime day, DateTime focused) {
    return _buildCell(day, true);
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: AppTheme.handwriting(size: 13, color: AppColors.inkLight)),
      ],
    );
  }

  Widget _buildLegend() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _legendItem(TaskColors.done, '70%+'),
          _legendItem(TaskColors.partial, '40-69%'),
          _legendItem(TaskColors.notDone, 'under 40%'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String selectedKey = formatDate(selectedDay);
    String selectedTitle = DateFormat('EEEE, d MMMM').format(selectedDay);

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: true,
        title: Text('Calendar', style: AppTheme.heading(size: 22)),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFBF6EA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: TableCalendar(
                firstDay: DateTime(2020, 1, 1),
                lastDay: DateTime(2100, 12, 31),
                focusedDay: focusedDay,
                calendarFormat: CalendarFormat.month,
                rowHeight: 50,
                selectedDayPredicate: _isSelected,
                onDaySelected: _onDaySelected,
                onPageChanged: _onPageChanged,
                headerStyle: HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                  titleTextStyle: AppTheme.heading(size: 20),
                  leftChevronIcon: const Icon(Icons.chevron_left, color: AppColors.leather),
                  rightChevronIcon: const Icon(Icons.chevron_right, color: AppColors.leather),
                ),
                daysOfWeekStyle: DaysOfWeekStyle(
                  weekdayStyle: AppTheme.handwriting(size: 14, color: AppColors.inkLight),
                  weekendStyle: AppTheme.handwriting(size: 14, color: AppColors.red),
                ),
                calendarStyle: CalendarStyle(
                  outsideTextStyle: AppTheme.handwriting(size: 16, color: AppColors.line),
                ),
                calendarBuilders: CalendarBuilders(
                  defaultBuilder: _buildDefaultCell,
                  todayBuilder: _buildTodayCell,
                  selectedBuilder: _buildSelectedCell,
                ),
              ),
            ),
            _buildLegend(),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 24),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFBF6EA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(selectedTitle, style: AppTheme.heading(size: 18)),
                  const SizedBox(height: 10),
                  DayTasksPanel(
                    key: ValueKey(selectedKey),
                    date: selectedKey,
                    onChanged: _loadStats,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}