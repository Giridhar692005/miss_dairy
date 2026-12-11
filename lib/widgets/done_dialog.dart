import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class DoneDialog extends StatefulWidget {
  final bool hasDiary;

  const DoneDialog({super.key, required this.hasDiary});

  @override
  State<DoneDialog> createState() => _DoneDialogState();
}

class _DoneDialogState extends State<DoneDialog> {
  bool isDone = false;

  void _onCheckChanged(bool? value) {
    setState(() {
      isDone = value ?? false;
    });
  }

  void _onOk() {
    Navigator.pop(context, isDone);
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> content = [];

    if (widget.hasDiary) {
      content.add(
        Text(
          "Ticking this will rewrite today's diary page from everything you have said.",
          style: AppTheme.handwriting(size: 15, color: AppColors.inkLight),
        ),
      );
      content.add(const SizedBox(height: 8));
    }

    content.add(
      CheckboxListTile(
        value: isDone,
        onChanged: _onCheckChanged,
        activeColor: AppColors.leather,
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        title: Text(
          "That's everything, write my diary",
          style: AppTheme.handwriting(size: 18),
        ),
      ),
    );

    return AlertDialog(
      backgroundColor: AppColors.paper,
      title: Text('Is that everything?', style: AppTheme.heading(size: 20)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: content,
      ),
      actions: [
        TextButton(
          onPressed: _onOk,
          child: Text(
            'OK',
            style: AppTheme.heading(size: 16, color: AppColors.leather),
          ),
        ),
      ],
    );
  }
}