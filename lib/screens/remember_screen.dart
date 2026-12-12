import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/reminder_database.dart';
import '../database/sample_data.dart';
import '../models/reminder_item.dart';
import '../theme/app_theme.dart';
import '../utils/time_parser.dart';
import '../widgets/add_item_sheet.dart';
import '../services/notification_service.dart';
import '../services/notification_service.dart';

class ReminderTile extends StatelessWidget {
  final ReminderItem item;
  final void Function(ReminderItem, bool) onToggle;
  final void Function(int) onDelete;

  const ReminderTile({
    super.key,
    required this.item,
    required this.onToggle,
    required this.onDelete,
  });

  void _handleChanged(bool? value) {
    onToggle(item, value ?? false);
  }

  void _handleDismissed(DismissDirection direction) {
    onDelete(item.id!);
  }

  String _whenLabel() {
    List<String> parts = [];
    if (item.date.isNotEmpty) {
      parts.add(DateFormat('EEE, d MMM').format(DateTime.parse(item.date)));
    }
    if (item.time.isNotEmpty) {
      parts.add(formatTimeLabel(item.time));
    }
    if (parts.isEmpty) {
      return 'No date';
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    bool overdue = !item.isDone &&
        item.date.isNotEmpty &&
        item.date.compareTo(formatDate(DateTime.now())) < 0;

    TextStyle titleStyle = AppTheme.handwriting(size: 19);
    if (item.isDone) {
      titleStyle = titleStyle.copyWith(
        decoration: TextDecoration.lineThrough,
        color: AppColors.inkLight,
      );
    }

    Color whenColor = AppColors.inkLight;
    if (overdue) {
      whenColor = AppColors.red;
    }

    return Dismissible(
      key: ValueKey('reminder-${item.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: _handleDismissed,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.red,
        child: const Icon(Icons.delete_outline, color: AppColors.paper),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFBF6EA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Checkbox(
              value: item.isDone,
              onChanged: _handleChanged,
              activeColor: AppColors.leather,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: titleStyle),
                    Text(
                      overdue ? '${_whenLabel()} · overdue' : _whenLabel(),
                      style: AppTheme.handwriting(size: 14, color: whenColor),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

class RememberScreen extends StatefulWidget {
  const RememberScreen({super.key});

  @override
  State<RememberScreen> createState() => _RememberScreenState();
}

class _RememberScreenState extends State<RememberScreen> {
  ReminderDatabase reminderDb = ReminderDatabase();
  List<ReminderItem> reminders = [];
  bool isLoading = true;
  String errorText = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      List<ReminderItem> loaded = await reminderDb.getAll();
      if (!mounted) return;
      setState(() {
        reminders = loaded;
        isLoading = false;
        errorText = '';
      });
    } catch (e) {
      debugPrint('Load reminders failed: $e');
      if (!mounted) return;
      setState(() {
        isLoading = false;
        errorText = 'Could not load reminders: $e';
      });
    }
  }

  Future<void> _openSheet(bool withVoice) async {
    await showAddItemSheet(
      context,
      mode: AddMode.reminder,
      date: formatDate(DateTime.now()),
      startWithVoice: withVoice,
    );
    if (!mounted) return;
    await _load();
  }

  void _onAddTap() {
    _openSheet(false);
  }

  void _onSpeakTap() {
    _openSheet(true);
  }

    Future<void> _onToggle(ReminderItem item, bool value) async {
    await reminderDb.setDone(item.id!, value);
    if (value) {
      await NotificationService.cancelReminder(item.id!);
    } else {
      await NotificationService.scheduleReminder(
        reminderId: item.id!,
        title: item.title,
        date: item.date,
        time: item.time,
      );
    }
    await _load();
  }

  Future<void> _onDelete(int id) async {
    // Remove from the list first, because a swiped tile must leave the tree
    List<ReminderItem> remaining = [];
    for (int i = 0; i < reminders.length; i++) {
      if (reminders[i].id != id) {
        remaining.add(reminders[i]);
      }
    }
    setState(() {
      reminders = remaining;
    });
    await reminderDb.deleteReminder(id);
    await NotificationService.cancelReminder(id);
  }

  Widget _buildList() {
    if (errorText.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            errorText,
            textAlign: TextAlign.center,
            style: AppTheme.handwriting(size: 16, color: AppColors.red),
          ),
        ),
      );
    }

    if (reminders.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Nothing to remember yet.\nTap Speak and say it.',
            textAlign: TextAlign.center,
            style: AppTheme.handwriting(size: 18, color: AppColors.inkLight),
          ),
        ),
      );
    }

    List<Widget> tiles = [];
    for (int i = 0; i < reminders.length; i++) {
      tiles.add(
        ReminderTile(
          key: ValueKey(reminders[i].id),
          item: reminders[i],
          onToggle: _onToggle,
          onDelete: _onDelete,
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      children: tiles,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: true,
        title: Text('Things to remember', style: AppTheme.heading(size: 20)),
      ),
      body: Column(
        children: [
          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.leather),
                  )
                : _buildList(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _onAddTap,
                    icon: const Icon(Icons.add),
                    label: Text('Add', style: AppTheme.heading(size: 16, color: AppColors.paper)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.leather,
                      foregroundColor: AppColors.paper,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _onSpeakTap,
                    icon: const Icon(Icons.mic),
                    label: Text('Speak', style: AppTheme.heading(size: 16, color: AppColors.leather)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.leather,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}