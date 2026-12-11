import 'package:flutter/material.dart';
import '../models/task_item.dart';
import '../theme/app_theme.dart';
import '../theme/task_colors.dart';
import '../utils/time_parser.dart';

class StatusButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const StatusButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color textColor = selected ? AppColors.paper : AppColors.ink;
    Color iconColor = selected ? AppColors.paper : color;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? color : AppColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 4),
            Text(label, style: AppTheme.handwriting(size: 14, color: textColor)),
          ],
        ),
      ),
    );
  }
}

class PartialNoteDialog extends StatefulWidget {
  final String initialNote;

  const PartialNoteDialog({super.key, required this.initialNote});

  @override
  State<PartialNoteDialog> createState() => _PartialNoteDialogState();
}

class _PartialNoteDialogState extends State<PartialNoteDialog> {
  late TextEditingController controller;

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _onCancel() {
    Navigator.pop(context);
  }

  void _onSave() {
    Navigator.pop(context, controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.paper,
      title: Text('How much did you do?', style: AppTheme.heading(size: 20)),
      content: TextField(
        controller: controller,
        autofocus: true,
        minLines: 1,
        maxLines: 3,
        cursorColor: AppColors.leather,
        style: AppTheme.handwriting(size: 18),
        decoration: InputDecoration(
          hintText: 'e.g. 3 of 5 problems',
          hintStyle: AppTheme.handwriting(size: 18, color: AppColors.line),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _onCancel,
          child: Text('Cancel', style: AppTheme.handwriting(size: 16, color: AppColors.inkLight)),
        ),
        TextButton(
          onPressed: _onSave,
          child: Text('Save', style: AppTheme.heading(size: 16, color: AppColors.leather)),
        ),
      ],
    );
  }
}

class TaskCard extends StatefulWidget {
  final TaskItem task;
  final void Function(TaskItem, String, String) onChange;
  final void Function(int) onDelete;

  const TaskCard({
    super.key,
    required this.task,
    required this.onChange,
    required this.onDelete,
  });

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  void _handleDismissed(DismissDirection direction) {
    widget.onDelete(widget.task.id!);
  }

  // Tapping the status that is already selected clears it back to pending
  void _toggle(String status) {
    if (widget.task.status == status) {
      widget.onChange(widget.task, TaskStatus.pending, '');
    } else {
      widget.onChange(widget.task, status, '');
    }
  }

  void _tapDone() {
    _toggle(TaskStatus.done);
  }

  void _tapNotDone() {
    _toggle(TaskStatus.notDone);
  }

  Widget _buildNoteDialog(BuildContext context) {
    return PartialNoteDialog(initialNote: widget.task.note);
  }

  Future<void> _tapPartial() async {
    if (widget.task.status == TaskStatus.partial) {
      widget.onChange(widget.task, TaskStatus.pending, '');
      return;
    }

    String? note = await showDialog<String>(
      context: context,
      builder: _buildNoteDialog,
    );
    if (note == null) {
      return;
    }
    widget.onChange(widget.task, TaskStatus.partial, note);
  }

  @override
  Widget build(BuildContext context) {
    TaskItem task = widget.task;
    Color statusColor = TaskColors.forStatus(task.status);

    TextStyle titleStyle = AppTheme.handwriting(size: 19);
    if (task.status == TaskStatus.done) {
      titleStyle = titleStyle.copyWith(
        decoration: TextDecoration.lineThrough,
        color: AppColors.inkLight,
      );
    }

    List<Widget> titleRow = [];
    if (task.time.isNotEmpty) {
      titleRow.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.paperDark,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            formatTimeLabel(task.time),
            style: AppTheme.heading(size: 12, color: AppColors.leather),
          ),
        ),
      );
      titleRow.add(const SizedBox(width: 8));
    }
    titleRow.add(Expanded(child: Text(task.title, style: titleStyle)));

    List<Widget> content = [Row(children: titleRow)];

    if (task.status == TaskStatus.partial && task.note.isNotEmpty) {
      content.add(const SizedBox(height: 4));
      content.add(
        Text(
          task.note,
          style: AppTheme.handwriting(size: 15, color: TaskColors.partial),
        ),
      );
    }

    content.add(const SizedBox(height: 8));
    content.add(
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          StatusButton(
            icon: Icons.check,
            label: 'Done',
            selected: task.status == TaskStatus.done,
            color: TaskColors.done,
            onTap: _tapDone,
          ),
          StatusButton(
            icon: Icons.timelapse,
            label: 'Partly',
            selected: task.status == TaskStatus.partial,
            color: TaskColors.partial,
            onTap: _tapPartial,
          ),
          StatusButton(
            icon: Icons.close,
            label: 'Not done',
            selected: task.status == TaskStatus.notDone,
            color: TaskColors.notDone,
            onTap: _tapNotDone,
          ),
        ],
      ),
    );

    return Dismissible(
      key: ValueKey('dismiss-${task.id}'),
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
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 5, color: statusColor),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: content,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}