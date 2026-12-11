import 'package:flutter/material.dart';
import '../database/task_database.dart';
import '../models/task_item.dart';
import '../theme/app_theme.dart';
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
  TextEditingController addController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  @override
  void dispose() {
    addController.dispose();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    List<TaskItem> loaded = await taskDb.getTasksForDate(widget.date);
    if (!mounted) return;
    setState(() {
      tasks = loaded;
      isLoading = false;
    });
  }

  void _notifyChanged() {
    if (widget.onChanged != null) {
      widget.onChanged!();
    }
  }

    Future<void> _addTask(String text) async {
    String title = text.trim();
    if (title.isEmpty) {
      return;
    }

    try {
      await taskDb.addTask(widget.date, title);
      addController.clear();
      await _loadTasks();
      _notifyChanged();
    } catch (e) {
      debugPrint('Add task failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not add task: $e')),
      );
    }
  }

  void _onSubmitted(String text) {
    _addTask(text);
  }

  void _onAddPressed() {
    _addTask(addController.text);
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

  Widget _buildAddBox() {
    return Container(
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: AppColors.paperDark,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: addController,
              onSubmitted: _onSubmitted,
              textInputAction: TextInputAction.done,
              cursorColor: AppColors.leather,
              style: AppTheme.handwriting(size: 18),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Add a task (e.g. Walk at 5 am)',
                hintStyle: AppTheme.handwriting(size: 17, color: AppColors.line),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle),
            color: AppColors.leather,
            onPressed: _onAddPressed,
          ),
        ],
      ),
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

    if (tasks.isEmpty) {
      items.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Nothing planned yet.\nAdd a task below.',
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
    items.add(_buildAddBox());

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items);
  }
}