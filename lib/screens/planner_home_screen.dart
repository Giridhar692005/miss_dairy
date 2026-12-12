import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/sample_data.dart';
import '../theme/app_theme.dart';
import '../widgets/day_tasks_panel.dart';
import 'day_plan_screen.dart';
import 'home_screen.dart';
import 'planner_calendar_screen.dart';
import 'security_screen.dart';
import 'diary_book_screen.dart';
import '../services/language_preference_service.dart';
import '../widgets/plan_options_sheet.dart';
import 'remember_screen.dart';

class MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const MenuTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFBF6EA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Icon(icon, size: 30, color: AppColors.leather),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTheme.heading(size: 17)),
                  Text(
                    subtitle,
                    style: AppTheme.handwriting(size: 15, color: AppColors.inkLight),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.inkLight),
          ],
        ),
      ),
    );
  }
}

class PlannerHomeScreen extends StatefulWidget {
  const PlannerHomeScreen({super.key});

  @override
  State<PlannerHomeScreen> createState() => _PlannerHomeScreenState();
}

class _PlannerHomeScreenState extends State<PlannerHomeScreen> {
  // Changing this number rebuilds today's panel so it reloads from the database
  int refreshCounter = 0;

  String _greeting() {
    int hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _buildCalendarScreen(BuildContext context) {
    return const PlannerCalendarScreen();
  }

  Widget _buildDiaryScreen(BuildContext context) {
    return const HomeScreen();
  }

  Widget _buildSecurityScreen(BuildContext context) {
    return const SecurityScreen();
  }

  Future<void> _openScreen(WidgetBuilder builder) async {
    await Navigator.push(context, MaterialPageRoute(builder: builder));
    if (!mounted) return;
    setState(() {
      refreshCounter = refreshCounter + 1;
    });
  }

  void _openCalendar() {
    _openScreen(_buildCalendarScreen);
  }

  void _openDiary() {
    _openScreen(_buildDiaryScreen);
  }

  void _openDiaryBook() {
    _openScreen((context) => const DiaryBookScreen());
  }

  void _openSecurity() {
    _openScreen(_buildSecurityScreen);
  }
  
    DateTime? planDay;

  Widget _buildPlanSheet(BuildContext context) {
    return const PlanOptionsSheet();
  }

  String _planHeading(DateTime day) {
    String key = formatDate(day);
    if (key == formatDate(DateTime.now())) {
      return 'Plan for today';
    }
    if (key == formatDate(DateTime.now().add(const Duration(days: 1)))) {
      return 'Plan for tomorrow';
    }
    return 'Plan for ${DateFormat('EEEE, d MMMM').format(day)}';
  }

  Widget _buildPlanScreen(BuildContext context) {
    return DayPlanScreen(
      date: formatDate(planDay!),
      heading: _planHeading(planDay!),
    );
  }

  Future<void> _openPlan() async {
    DateTime? chosen = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: AppColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: _buildPlanSheet,
    );
    if (chosen == null) return;
    if (!mounted) return;
    planDay = chosen;
    _openScreen(_buildPlanScreen);
  }

  Widget _buildRememberScreen(BuildContext context) {
    return const RememberScreen();
  }

  void _openRemember() {
    _openScreen(_buildRememberScreen);
  }

  final LanguagePreferenceService _languageService =
    LanguagePreferenceService();

String selectedLanguage = 'english';

@override
void initState() {
  super.initState();
  _loadLanguage();
}

Future<void> _loadLanguage() async {
  final language = await _languageService.getLanguage();
  if (!mounted) return;

  setState(() {
    selectedLanguage = language;
  });
}

Future<void> _changeLanguage(String language) async {
  await _languageService.setLanguage(language);

  if (!mounted) return;

  setState(() {
    selectedLanguage = language;
  });
}

  @override
  Widget build(BuildContext context) {
    DateTime now = DateTime.now();
    String dateTitle = DateFormat('EEEE, d MMMM').format(now);

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        title: Text(dateTitle, style: AppTheme.heading(size: 20)),
        actions: [
          PopupMenuButton<String>(
                 icon: const Icon(Icons.translate, color: AppColors.leather),
                tooltip: 'Diary language',
                initialValue: selectedLanguage,
                onSelected: _changeLanguage,
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'english',
                    child: Text('English'),
                  ),
                  PopupMenuItem(
                    value: 'hindi',
                    child: Text('हिन्दी'),
                  ),
                  PopupMenuItem(
                    value: 'hinglish',
                    child: Text('Hinglish'),
                  ),
                ],
              ),
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            color: AppColors.leather,
            onPressed: _openCalendar,
          ),
          IconButton(
            icon: const Icon(Icons.lock_outline),
            color: AppColors.leather,
            onPressed: _openSecurity,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_greeting(), style: AppTheme.handwriting(size: 22, color: AppColors.inkLight)),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Today's tasks", style: AppTheme.heading(size: 18)),
                  const SizedBox(height: 10),
                  DayTasksPanel(
                    key: ValueKey(refreshCounter),
                    date: formatDate(now),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            MenuTile(
              icon: Icons.menu_book,
              title: 'Enter diary',
              subtitle: 'Write or speak about your day',
              onTap: _openDiary,
            ),
            MenuTile(
              icon: Icons.auto_stories,
              title: 'View my diary',
              subtitle: 'Read your written pages like a book',
              onTap: _openDiaryBook,
            ),
            MenuTile(
              icon: Icons.event_note,
              title: 'Plan a day',
              subtitle: 'Today, tomorrow or any date',
              onTap: _openPlan,
            ),
            MenuTile(
              icon: Icons.push_pin_outlined,
              title: 'Things to remember',
              subtitle: 'Speak or type, never forget',
              onTap: _openRemember,
            ),
          ],
        ),
      ),
    );
  }
}