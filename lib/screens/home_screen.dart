import 'search_screen.dart';
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import '../database/diary_database.dart';
import '../database/sample_data.dart';
import 'date_screen.dart';
import '../theme/app_theme.dart';
import 'security_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DiaryDatabase db = DiaryDatabase();
  List<String> entryDates = [];
  DateTime focusedDay = DateTime.now();
  DateTime? selectedDay;
  String? errorText;

   @override
  void initState() {
    super.initState();
    _startUp();
  }

  // Runs once when the screen opens: add sample data, then load dates
  Future<void> _startUp() async {
    try {
      await insertSampleData(db);
    } catch (e) {
      errorText = 'Sample data failed: $e';
    }
    await _loadDates();
  }

  Future<void> _loadDates() async {
    try {
      List<String> dates = await db.getAllDates();
      if (!mounted) return;
      setState(() {
        entryDates = dates;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorText = 'Load failed: $e';
      });
    }
  }
  // The calendar calls this for every visible day.
  // Returning a non-empty list makes it draw a dot under that day.
  List<String> _getEventsForDay(DateTime day) {
    if (entryDates.contains(formatDate(day))) {
      return ['entry'];
    }
    return [];
  }

  bool _isSelected(DateTime day) {
    return isSameDay(selectedDay, day);
  }

  Future<void> _onDaySelected(DateTime selected, DateTime focused) async {
    setState(() {
      selectedDay = selected;
      focusedDay = focused;
    });

    // Open the date page and wait until the user comes back
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (BuildContext context) {
          return DateScreen(date: formatDate(selected));
        },
      ),
    );

    // Entry may have been added, edited or deleted, so refresh the dots
    _loadDates();
  }
    Widget _buildSecurityScreen(BuildContext context) {
    return const SecurityScreen();
  }

  Future<void> _openSecurity() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: _buildSecurityScreen),
    );
  }
    Widget _buildSearchScreen(BuildContext context) {
    return const SearchScreen();
  }

  Future<void> _openSearch() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: _buildSearchScreen),
    );
    // Entries may have changed while searching
    _loadDates();
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        centerTitle: true,
        title: Text('My Diary', style: AppTheme.heading(size: 26)),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            color: AppColors.leather,
            onPressed: _openSearch,
          ),
          IconButton(
            icon: const Icon(Icons.lock_outline),
            color: AppColors.leather,
            onPressed: _openSecurity,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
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
                selectedDayPredicate: _isSelected,
                eventLoader: _getEventsForDay,
                onDaySelected: _onDaySelected,
                headerStyle: HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                  titleTextStyle: AppTheme.heading(size: 20),
                  leftChevronIcon: const Icon(
                    Icons.chevron_left,
                    color: AppColors.leather,
                  ),
                  rightChevronIcon: const Icon(
                    Icons.chevron_right,
                    color: AppColors.leather,
                  ),
                ),
                daysOfWeekStyle: DaysOfWeekStyle(
                  weekdayStyle: AppTheme.handwriting(
                    size: 14,
                    color: AppColors.inkLight,
                  ),
                  weekendStyle: AppTheme.handwriting(
                    size: 14,
                    color: AppColors.red,
                  ),
                ),
                calendarStyle: CalendarStyle(
                  defaultTextStyle: AppTheme.handwriting(size: 17),
                  weekendTextStyle: AppTheme.handwriting(size: 17),
                  outsideTextStyle: AppTheme.handwriting(
                    size: 17,
                    color: AppColors.line,
                  ),
                  todayDecoration: BoxDecoration(
                    color: Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.leather, width: 1.5),
                  ),
                  todayTextStyle: AppTheme.handwriting(
                    size: 17,
                    color: AppColors.leather,
                    weight: FontWeight.bold,
                  ),
                  selectedDecoration: const BoxDecoration(
                    color: AppColors.leather,
                    shape: BoxShape.circle,
                  ),
                  selectedTextStyle: AppTheme.handwriting(
                    size: 17,
                    color: AppColors.paper,
                  ),
                  markerDecoration: const BoxDecoration(
                    color: AppColors.red,
                    shape: BoxShape.circle,
                  ),
                  markersMaxCount: 1,
                  markerSize: 6,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '${entryDates.length} pages written',
                style: AppTheme.handwriting(size: 18, color: AppColors.inkLight),
              ),
            ),
            if (errorText != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  errorText!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
          ],
        ),
      ),
    );
  }
}