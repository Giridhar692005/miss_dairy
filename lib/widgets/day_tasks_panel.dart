import 'package:flutter/material.dart';
import '../database/task_database.dart';
import '../models/task_item.dart';
import '../theme/app_theme.dart';
import 'add_item_sheet.dart';
import 'task_card.dart';

class DayTasksPanel extends StatefulWidget {
  final String date;
  final VoidCallback? onChanged;

  const DayTasksPanel({super.key, required this.date, this.onChanged});

  @override
  State<DayTasksPanel> createState() => _DayTasksPanelState();
}

class _DayTasksPanelState extends State<DayTasksPanel> {
  TaskDatabase taskDb = TaskDatabase();
  List<TaskItem> tasks = [];
  bool isLoading = true;
  String errorText = '';

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    try {
      List<TaskItem> loaded = await taskDb.getTasksForDate(widget.date);
      if (!mounted) return;
      setState(() {
        tasks = loaded;
        isLoading = false;
        errorText = '';
      });
    } catch (e) {
      debugPrint('Load tasks failed: $e');
      if (!mounted) return;
      setState(() {
        isLoading = false;
        errorText = 'Could not load tasks: $e';
      });
    }
  }

  void _notifyChanged() {
    if (widget.onChanged != null) {
      widget.onChanged!();
    }
  }

  Future<void> _openAddSheet(bool withVoice) async {
    await showAddItemSheet(
      context,
      mode: AddMode.task,
      date: widget.date,
      startWithVoice: withVoice,
    );
    if (!mounted) return;
    await _loadTasks();
    _notifyChanged();
  }

  void _onAddTap() {
    _openAddSheet(false);
  }

  void _onSpeakTap() {
    _openAddSheet(true);
  }

  Future<void> _onStatusChanged(TaskItem task, String status, String note) async {
    await taskDb.updateStatus(task.id!, status, note);
    await _loadTasks();
    _notifyChanged();
  }

  Future<void> _onDelete(int id) async {
    // Remove from the list right away, because a swiped card must leave the tree
    List<TaskItem> remaining = [];
    for (int i = 0; i < tasks.length; i++) {
      if (tasks[i].id != id) {
        remaining.add(tasks[i]);
      }
    }
    setState(() {
      tasks = remaining;
    });

    await taskDb.deleteTask(id);
    _notifyChanged();
  }

  Widget _buildProgress() {
    if (tasks.isEmpty) {
      return const SizedBox.shrink();
    }

    double score = 0;
    int doneCount = 0;
    for (int i = 0; i < tasks.length; i++) {
      if (tasks[i].status == TaskStatus.done) {
        score = score + 1;
        doneCount = doneCount + 1;
      } else if (tasks[i].status == TaskStatus.partial) {
        score = score + 0.5;
      }
    }
    double fraction = score / tasks.length;
    int percent = (fraction * 100).round();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$doneCount of ${tasks.length} done',
                style: AppTheme.handwriting(size: 16, color: AppColors.inkLight),
              ),
              Text('$percent%', style: AppTheme.heading(size: 18, color: AppColors.leather)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: AppColors.line,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.leather),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddButtons() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _onAddTap,
            icon: const Icon(Icons.add),
            label: Text('Add task', style: AppTheme.heading(size: 15, color: AppColors.paper)),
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
            label: Text('Speak', style: AppTheme.heading(size: 15, color: AppColors.leather)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.leather,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator(color: AppColors.leather)),
      );
    }

    List<Widget> items = [_buildProgress()];

    if (errorText.isNotEmpty) {
      items.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            errorText,
            textAlign: TextAlign.center,
            style: AppTheme.handwriting(size: 15, color: AppColors.red),
          ),
        ),
      );
    } else if (tasks.isEmpty) {
      items.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Nothing planned yet.\nTap Add task or Speak.',
            textAlign: TextAlign.center,
            style: AppTheme.handwriting(size: 18, color: AppColors.inkLight),
          ),
        ),
      );
    }

    for (int i = 0; i < tasks.length; i++) {
      items.add(
        TaskCard(
          key: ValueKey(tasks[i].id),
          task: tasks[i],
          onChange: _onStatusChanged,
          onDelete: _onDelete,
        ),
      );
    }

    items.add(const SizedBox(height: 8));
    items.add(_buildAddButtons());

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items);
  }
}