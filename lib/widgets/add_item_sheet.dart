import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../database/reminder_database.dart';
import '../database/sample_data.dart';
import '../database/task_database.dart';
import '../services/task_ai_service.dart';
import '../services/transcription_service.dart';
import '../theme/app_theme.dart';
import '../theme/task_colors.dart';
import '../utils/time_parser.dart';
import '../services/notification_service.dart';

enum AddMode { task, reminder }

Future<bool?> showAddItemSheet(
  BuildContext context, {
  required AddMode mode,
  required String date,
  bool startWithVoice = false,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (BuildContext sheetContext) {
      return AddItemSheet(
        mode: mode,
        initialDate: date,
        startWithVoice: startWithVoice,
      );
    },
  );
}

class AddItemSheet extends StatefulWidget {
  final AddMode mode;
  final String initialDate;
  final bool startWithVoice;

  const AddItemSheet({
    super.key,
    required this.mode,
    required this.initialDate,
    this.startWithVoice = false,
  });

  @override
  State<AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<AddItemSheet> {
  TaskDatabase taskDb = TaskDatabase();
  ReminderDatabase reminderDb = ReminderDatabase();
  TranscriptionService transcriptionService = TranscriptionService();
  TaskAiService aiService = TaskAiService();
  AudioRecorder recorder = AudioRecorder();
  TextEditingController textController = TextEditingController();

  late String chosenDate;
  bool isRecording = false;
  bool isWorking = false;
  bool didAdd = false;
  String workingLabel = '';
  String errorText = '';
  List<String> addedLines = [];

  @override
  void initState() {
    super.initState();
    chosenDate = widget.initialDate;
    if (widget.startWithVoice) {
      _startRecording();
    }
  }

  @override
  void dispose() {
    recorder.dispose();
    textController.dispose();
    super.dispose();
  }

  // ---------- Helpers ----------

  String _dateLabel(String date) {
    String today = formatDate(DateTime.now());
    String tomorrow = formatDate(DateTime.now().add(const Duration(days: 1)));
    if (date == today) return 'Today';
    if (date == tomorrow) return 'Tomorrow';
    return DateFormat('EEE, d MMM').format(DateTime.parse(date));
  }

  String _whenText(String date, String time) {
    List<String> parts = [];
    if (date.isNotEmpty) {
      parts.add(_dateLabel(date));
    }
    if (time.isNotEmpty) {
      parts.add(formatTimeLabel(time));
    }
    if (parts.isEmpty) {
      return '';
    }
    return ' (${parts.join(', ')})';
  }

  void _addLines(List<String> lines) {
    List<String> all = [];
    all.addAll(addedLines);
    all.addAll(lines);
    addedLines = all;
    didAdd = true;
  }

  Future<void> _pickDate() async {
    DateTime now = DateTime.now();
    DateTime todayOnly = DateTime(now.year, now.month, now.day);
    DateTime initial = DateTime.parse(chosenDate);
    DateTime first = todayOnly;
    if (initial.isBefore(todayOnly)) {
      first = initial;
    }

    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (picked == null) return;
    if (!mounted) return;
    setState(() {
      chosenDate = formatDate(picked);
    });
  }

  // ---------- Typing ----------

  Future<void> _addTyped() async {
    String text = textController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      isWorking = true;
      workingLabel = 'Saving...';
      errorText = '';
    });

    try {
      List<String> lines = [];
      if (widget.mode == AddMode.task) {
        await taskDb.addTask(chosenDate, text);
        lines.add('${_dateLabel(chosenDate)}: $text');
      } else {
                String reminderTime = extractTime(text);
        int reminderId = await reminderDb.addReminder(text, '', reminderTime);
        await NotificationService.scheduleReminder(
          reminderId: reminderId,
          title: text,
          date: '',
          time: reminderTime,
        );
        lines.add('Reminder: $text');
      }

      textController.clear();
      if (!mounted) return;
      setState(() {
        isWorking = false;
        _addLines(lines);
      });
    } catch (e) {
      debugPrint('Add failed: $e');
      if (!mounted) return;
      setState(() {
        isWorking = false;
        errorText = 'Could not save: $e';
      });
    }
  }

  void _addSmart() {
    String text = textController.text.trim();
    if (text.isEmpty) return;
    _runAi(text);
  }

  // ---------- Voice ----------

  Future<void> _toggleRecording() async {
    if (isRecording) {
      await _stopAndProcess();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    bool allowed = await recorder.hasPermission();
    if (!allowed) {
      if (!mounted) return;
      setState(() {
        errorText = 'Microphone permission denied';
      });
      return;
    }

    Directory folder = await getTemporaryDirectory();
    String path = p.join(folder.path, 'plan_recording.m4a');

    await recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );

    if (!mounted) return;
    setState(() {
      isRecording = true;
      errorText = '';
    });
  }

  Future<void> _stopAndProcess() async {
    String? path = await recorder.stop();
    if (!mounted) return;

    setState(() {
      isRecording = false;
    });

    if (path == null) {
      setState(() {
        errorText = 'Recording failed';
      });
      return;
    }

    setState(() {
      isWorking = true;
      workingLabel = 'Listening to your words...';
      errorText = '';
    });

    String spoken = '';
    try {
      TranscriptionResult result = await transcriptionService.transcribe(path);
      spoken = result.text.trim();
      if (spoken.isEmpty) {
        throw Exception('No speech detected');
      }
    } catch (e) {
      debugPrint('Transcription failed: $e');
      if (!mounted) return;
      setState(() {
        isWorking = false;
        errorText = 'Could not hear that: $e';
      });
      return;
    }

    if (!mounted) return;
    textController.text = spoken;
    await _runAi(spoken);
  }

  // ---------- AI ----------

  Future<void> _runAi(String text) async {
    setState(() {
      isWorking = true;
      workingLabel = 'Planning...';
      errorText = '';
    });

    try {
      String today = formatDate(DateTime.now());
      String defaultDate = today;
      if (widget.mode == AddMode.task) {
        defaultDate = chosenDate;
      }

      List<ParsedItem> items = await aiService.parse(
        text: text,
        today: today,
        defaultDate: defaultDate,
      );

      if (items.isEmpty) {
        if (!mounted) return;
        setState(() {
          isWorking = false;
          errorText = 'I could not find a task in that. Try again or type it.';
        });
        return;
      }

      List<String> lines = [];
      for (int i = 0; i < items.length; i++) {
        ParsedItem item = items[i];
        if (item.kind == 'reminder') {
                    int reminderId = await reminderDb.addReminder(item.title, item.date, item.time);
          await NotificationService.scheduleReminder(
            reminderId: reminderId,
            title: item.title,
            date: item.date,
            time: item.time,
          );
          lines.add('Reminder: ${item.title}${_whenText(item.date, item.time)}');
        } else {
          String date = item.date;
          if (date.isEmpty) {
            date = chosenDate;
          }
          await taskDb.addTask(date, item.title, time: item.time);
          lines.add('${_dateLabel(date)}: ${item.title}');
        }
      }

      textController.clear();
      if (!mounted) return;
      setState(() {
        isWorking = false;
        _addLines(lines);
      });
    } catch (e) {
      debugPrint('AI add failed: $e');
      if (!mounted) return;
      setState(() {
        isWorking = false;
        errorText =
            'Could not plan that: $e\nYour words are in the box. Edit them and tap Add.';
      });
    }
  }

  void _close() {
    Navigator.pop(context, didAdd);
  }

  // ---------- UI ----------

  Widget _buildDateChip() {
    return GestureDetector(
      onTap: _pickDate,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.paperDark,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.event, size: 18, color: AppColors.leather),
            const SizedBox(width: 6),
            Text(
              'For: ${_dateLabel(chosenDate)}',
              style: AppTheme.handwriting(size: 16),
            ),
            const Icon(Icons.arrow_drop_down, color: AppColors.inkLight),
          ],
        ),
      ),
    );
  }

  Widget _buildMicArea() {
    Widget status;
    if (isRecording) {
      status = Text(
        'Listening... tap to stop',
        style: AppTheme.handwriting(size: 17, color: AppColors.red),
      );
    } else if (isWorking) {
      status = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.leather),
          ),
          const SizedBox(width: 10),
          Text(workingLabel, style: AppTheme.handwriting(size: 17, color: AppColors.inkLight)),
        ],
      );
    } else {
      status = Text(
        'Tap the mic and say it.\nExample: "Tomorrow gym at 6, call mom, remind me about the fee on Friday"',
        textAlign: TextAlign.center,
        style: AppTheme.handwriting(size: 15, color: AppColors.inkLight),
      );
    }

    VoidCallback? micTap = _toggleRecording;
    if (isWorking) {
      micTap = null;
    }

    return Column(
      children: [
        GestureDetector(
          onTap: micTap,
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: isRecording ? AppColors.red : AppColors.leather,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isRecording ? Icons.stop : Icons.mic,
              color: AppColors.paper,
              size: 32,
            ),
          ),
        ),
        const SizedBox(height: 10),
        status,
      ],
    );
  }

  Widget _buildAdded() {
    List<Widget> rows = [
      Text('Added', style: AppTheme.heading(size: 14, color: AppColors.inkLight)),
      const SizedBox(height: 6),
    ];

    for (int i = 0; i < addedLines.length; i++) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.check_circle, size: 18, color: TaskColors.done),
              const SizedBox(width: 6),
              Expanded(
                child: Text(addedLines[i], style: AppTheme.handwriting(size: 16)),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.paperDark,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows),
    );
  }

  @override
  Widget build(BuildContext context) {
    double bottomInset = MediaQuery.of(context).viewInsets.bottom;
    bool isTask = widget.mode == AddMode.task;
    bool isBusy = isWorking || isRecording;

    VoidCallback? addTap = _addTyped;
    VoidCallback? smartTap = _addSmart;
    if (isBusy) {
      addTap = null;
      smartTap = null;
    }

    List<Widget> items = [
      Text(
        isTask ? 'Add a task' : 'Add something to remember',
        style: AppTheme.heading(size: 20),
      ),
      const SizedBox(height: 12),
    ];

    if (isTask) {
      items.add(_buildDateChip());
      items.add(const SizedBox(height: 12));
    }

    items.add(
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.paperDark,
          borderRadius: BorderRadius.circular(10),
        ),
        child: TextField(
          controller: textController,
          minLines: 1,
          maxLines: 4,
          cursorColor: AppColors.leather,
          style: AppTheme.handwriting(size: 18),
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: isTask ? 'e.g. Walk at 5 am' : 'e.g. Pay the hostel fee',
            hintStyle: AppTheme.handwriting(size: 17, color: AppColors.line),
          ),
        ),
      ),
    );

    items.add(const SizedBox(height: 12));
    items.add(
      Row(
        children: [
          Expanded(
            child: ElevatedButton(
              onPressed: addTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.leather,
                foregroundColor: AppColors.paper,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Text('Add', style: AppTheme.heading(size: 16, color: AppColors.paper)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: smartTap,
              icon: const Icon(Icons.auto_awesome, size: 18),
              label: Text('Smart add', style: AppTheme.heading(size: 15, color: AppColors.leather)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.leather,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );

    items.add(const SizedBox(height: 18));
    items.add(_buildMicArea());

    if (errorText.isNotEmpty) {
      items.add(const SizedBox(height: 12));
      items.add(
        Text(errorText, style: AppTheme.handwriting(size: 15, color: AppColors.red)),
      );
    }

    if (addedLines.isNotEmpty) {
      items.add(_buildAdded());
    }

    items.add(const SizedBox(height: 14));
    items.add(
      SizedBox(
        width: double.infinity,
        child: TextButton(
          onPressed: _close,
          child: Text('Done', style: AppTheme.heading(size: 16, color: AppColors.leather)),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 12 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: items,
        ),
      ),
    );
  }
}