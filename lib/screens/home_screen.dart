import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';
import '../database/diary_database.dart';
import '../database/sample_data.dart';
import 'date_screen.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Miss Diary')),
      body: Column(
        children: [
          TableCalendar(
            firstDay: DateTime(2020, 1, 1),
            lastDay: DateTime(2100, 12, 31),
            focusedDay: focusedDay,
            calendarFormat: CalendarFormat.month,
            headerStyle: const HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
            ),
            selectedDayPredicate: _isSelected,
            eventLoader: _getEventsForDay,
            onDaySelected: _onDaySelected,
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Tap a day to open its entry'),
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
    );
  }
}