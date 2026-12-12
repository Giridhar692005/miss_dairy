import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../database/sample_data.dart';
import '../database/task_database.dart';
import '../models/task_item.dart';
import '../services/transcription_service.dart';
import '../theme/app_theme.dart';
import '../theme/task_colors.dart';
import '../utils/answer_parser.dart';
import '../utils/time_parser.dart';
import 'day_plan_screen.dart';

enum CheckInStage { question, partialNote, moveQuestion, summary }

class BigAnswerButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const BigAnswerButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color shown = color;
    if (onTap == null) {
      shown = AppColors.line;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: shown,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.paper, size: 26),
            const SizedBox(height: 4),
            Text(label, style: AppTheme.handwriting(size: 16, color: AppColors.paper)),
          ],
        ),
      ),
    );
  }
}

class CheckInScreen extends StatefulWidget {
  final String date;

  const CheckInScreen({super.key, required this.date});

  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  TaskDatabase taskDb = TaskDatabase();
  TranscriptionService transcriptionService = TranscriptionService();
  AudioRecorder recorder = AudioRecorder();
  FlutterTts tts = FlutterTts();
  TextEditingController noteController = TextEditingController();

  List<TaskItem> tasks = [];
  int index = 0;
  bool isLoading = true;
  bool voiceOn = true;
  bool isRecording = false;
  bool isListening = false;
  bool isSaving = false;
  String message = '';
  CheckInStage stage = CheckInStage.question;

  int doneCount = 0;
  int partialCount = 0;
  int notDoneCount = 0;
  int skippedCount = 0;
  int movedCount = 0;
  double finalScore = 0;
  int finalTotal = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    tts.stop();
    recorder.dispose();
    noteController.dispose();
    super.dispose();
  }

  // ---------- Helpers ----------

  bool _isToday() {
    return widget.date == formatDate(DateTime.now());
  }

  DateTime _nextPlanDate() {
    if (_isToday()) {
      return DateTime.now().add(const Duration(days: 1));
    }
    return DateTime.now();
  }

  String _nextPlanLabel() {
    if (_isToday()) {
      return 'tomorrow';
    }
    return 'today';
  }

  bool _isHindi(String text) {
    return RegExp(r'[\u0900-\u097F]').hasMatch(text);
  }

  Future<void> _speak(String text, bool hindi) async {
    if (!voiceOn) return;
    try {
      await tts.stop();
      await tts.setSpeechRate(0.5);
      if (hindi) {
        await tts.setLanguage('hi-IN');
      } else {
        await tts.setLanguage('en-IN');
      }
      await tts.speak(text);
    } catch (e) {
      debugPrint('Speech failed: $e');
    }
  }

  Future<void> _speakCurrent() async {
    if (index >= tasks.length) return;
    String title = tasks[index].title;
    bool hindi = _isHindi(title);
    if (hindi) {
      await _speak('क्या आपने यह पूरा किया: $title', true);
    } else {
      await _speak('Did you finish: $title', false);
    }
  }

  void _toggleVoice() {
    setState(() {
      voiceOn = !voiceOn;
    });
    if (!voiceOn) {
      tts.stop();
    }
  }

  // Runs one action at a time, so a double tap cannot answer twice
  Future<void> _guarded(Future<void> Function() action) async {
    if (isSaving) return;
    isSaving = true;
    try {
      await action();
    } catch (e) {
      debugPrint('Check-in action failed: $e');
      if (mounted) {
        setState(() {
          message = 'Something went wrong: $e';
        });
      }
    } finally {
      isSaving = false;
    }
  }

  // ---------- Loading ----------

  Future<void> _load() async {
    try {
      List<TaskItem> loaded = await taskDb.getPendingTasks(widget.date);
      if (!mounted) return;
      setState(() {
        tasks = loaded;
        isLoading = false;
      });
      if (loaded.isEmpty) {
        await _finish();
      } else {
        await _speakCurrent();
      }
    } catch (e) {
      debugPrint('Check-in load failed: $e');
      if (!mounted) return;
      setState(() {
        isLoading = false;
        message = 'Could not load tasks: $e';
      });
    }
  }

  // ---------- Answers ----------

  Future<void> _saveStatus(String status, String note) async {
    TaskItem task = tasks[index];
    await taskDb.updateStatus(task.id!, status, note);
  }

  Future<void> _next() async {
    if (!mounted) return;
    int nextIndex = index + 1;
    if (nextIndex >= tasks.length) {
      await _finish();
      return;
    }
    setState(() {
      index = nextIndex;
      stage = CheckInStage.question;
      message = '';
    });
    await _speakCurrent();
  }

  Future<void> _answerDone() async {
    await _saveStatus(TaskStatus.done, '');
    doneCount = doneCount + 1;
    await _next();
  }

  void _askPartialNote(String note) {
    noteController.text = note;
    setState(() {
      stage = CheckInStage.partialNote;
      message = '';
    });
    _speak('How much did you do?', false);
  }

  Future<void> _saveNote() async {
    String note = noteController.text.trim();
    await _saveStatus(TaskStatus.partial, note);
    partialCount = partialCount + 1;
    noteController.clear();
    await _next();
  }

  Future<void> _answerNotDone() async {
    await _saveStatus(TaskStatus.notDone, '');
    notDoneCount = notDoneCount + 1;
    if (!mounted) return;
    setState(() {
      stage = CheckInStage.moveQuestion;
      message = '';
    });
    await _speak('Move it to ${_nextPlanLabel()}?', false);
  }

  Future<void> _moveYes() async {
    TaskItem task = tasks[index];
    await taskDb.addTask(formatDate(_nextPlanDate()), task.title);
    movedCount = movedCount + 1;
    await _next();
  }

  Future<void> _moveNo() async {
    await _next();
  }

  Future<void> _skip() async {
    skippedCount = skippedCount + 1;
    await _next();
  }

  Future<void> _markAllDone() async {
    for (int i = index; i < tasks.length; i++) {
      await taskDb.updateStatus(tasks[i].id!, TaskStatus.done, '');
      doneCount = doneCount + 1;
    }
    await _finish();
  }

  void _tapDone() {
    _guarded(_answerDone);
  }

  void _tapPartial() {
    _askPartialNote('');
  }

  void _tapNotDone() {
    _guarded(_answerNotDone);
  }

  void _tapSkip() {
    _guarded(_skip);
  }

  void _tapAllDone() {
    _guarded(_markAllDone);
  }

  void _tapSaveNote() {
    _guarded(_saveNote);
  }

  void _tapMoveYes() {
    _guarded(_moveYes);
  }

  void _tapMoveNo() {
    _guarded(_moveNo);
  }

  Future<void> _finish() async {
    await tts.stop();
    List<TaskItem> all = await taskDb.getTasksForDate(widget.date);

    double score = 0;
    for (int i = 0; i < all.length; i++) {
      if (all[i].status == TaskStatus.done) {
        score = score + 1;
      } else if (all[i].status == TaskStatus.partial) {
        score = score + 0.5;
      }
    }

    if (!mounted) return;
    setState(() {
      finalScore = score;
      finalTotal = all.length;
      stage = CheckInStage.summary;
      isLoading = false;
    });

    int percent = 0;
    if (all.isNotEmpty) {
      percent = (score / all.length * 100).round();
    }
    await _speak('Check-in complete. You finished $percent percent of your plan.', false);
  }

  // ---------- Voice answers ----------

  Future<void> _toggleMic() async {
    if (isRecording) {
      await _stopAndUnderstand();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    await tts.stop();
    bool allowed = await recorder.hasPermission();
    if (!allowed) {
      if (!mounted) return;
      setState(() {
        message = 'Microphone permission denied';
      });
      return;
    }

    Directory folder = await getTemporaryDirectory();
    String path = p.join(folder.path, 'checkin_answer.m4a');
    await recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );

    if (!mounted) return;
    setState(() {
      isRecording = true;
      message = '';
    });
  }

  Future<void> _stopAndUnderstand() async {
    int startIndex = index;
    String? path = await recorder.stop();
    if (!mounted) return;

    setState(() {
      isRecording = false;
    });

    if (path == null) {
      setState(() {
        message = 'Recording failed';
      });
      return;
    }

    setState(() {
      isListening = true;
      message = '';
    });

    String spoken = '';
    try {
      TranscriptionResult result = await transcriptionService.transcribe(path);
      spoken = result.text.trim();
    } catch (e) {
      debugPrint('Answer transcription failed: $e');
      if (!mounted) return;
      setState(() {
        isListening = false;
        message = 'Could not hear that: $e';
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      isListening = false;
    });

    if (index != startIndex || stage != CheckInStage.question) {
      return;
    }

    ParsedAnswer? answer = parseAnswer(spoken);
    if (answer == null) {
      setState(() {
        message = 'I heard "$spoken" but could not tell. Please tap a button.';
      });
      return;
    }

    if (answer.status == TaskStatus.done) {
      _tapDone();
    } else if (answer.status == TaskStatus.partial) {
      _askPartialNote(answer.note);
    } else {
      _tapNotDone();
    }
  }

  // ---------- Navigation ----------

  Widget _buildPlanScreen(BuildContext context) {
    return DayPlanScreen(
      date: formatDate(_nextPlanDate()),
      heading: 'Plan for ${_nextPlanLabel()}',
    );
  }

  void _openPlan() {
    Navigator.push(context, MaterialPageRoute(builder: _buildPlanScreen));
  }

  void _close() {
    Navigator.pop(context);
  }

  // ---------- UI ----------

  VoidCallback? _unlessBusy(VoidCallback tap) {
    if (isRecording || isListening) {
      return null;
    }
    return tap;
  }

  Widget _buildProgress() {
    double fraction = index / tasks.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Task ${index + 1} of ${tasks.length}',
          style: AppTheme.handwriting(size: 16, color: AppColors.inkLight),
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
    );
  }

  Widget _buildTaskCard(String question) {
    TaskItem task = tasks[index];

    List<Widget> items = [
      Text(question, style: AppTheme.handwriting(size: 18, color: AppColors.inkLight)),
      const SizedBox(height: 10),
    ];

    if (task.time.isNotEmpty) {
      items.add(
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.paperDark,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            formatTimeLabel(task.time),
            style: AppTheme.heading(size: 13, color: AppColors.leather),
          ),
        ),
      );
    }

    items.add(Text(task.title, style: AppTheme.handwriting(size: 28)));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF6EA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: items),
    );
  }

  Widget _buildMic() {
    Widget status;
    if (isRecording) {
      status = Text(
        'Listening... tap to stop',
        style: AppTheme.handwriting(size: 16, color: AppColors.red),
      );
    } else if (isListening) {
      status = Text(
        'Understanding your answer...',
        style: AppTheme.handwriting(size: 16, color: AppColors.inkLight),
      );
    } else {
      status = Text(
        'Or tap the mic and say: done, partly, or not done',
        textAlign: TextAlign.center,
        style: AppTheme.handwriting(size: 15, color: AppColors.inkLight),
      );
    }

    VoidCallback? micTap = _toggleMic;
    if (isListening) {
      micTap = null;
    }

    return Column(
      children: [
        GestureDetector(
          onTap: micTap,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: isRecording ? AppColors.red : AppColors.leather,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isRecording ? Icons.stop : Icons.mic,
              color: AppColors.paper,
              size: 28,
            ),
          ),
        ),
        const SizedBox(height: 8),
        status,
      ],
    );
  }

  Widget _buildQuestionStage() {
    int remaining = tasks.length - index;

    List<Widget> items = [
      _buildProgress(),
      const SizedBox(height: 16),
      _buildTaskCard('Did you finish this?'),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: BigAnswerButton(
              icon: Icons.check,
              label: 'Done',
              color: TaskColors.done,
              onTap: _unlessBusy(_tapDone),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BigAnswerButton(
              icon: Icons.timelapse,
              label: 'Partly',
              color: TaskColors.partial,
              onTap: _unlessBusy(_tapPartial),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BigAnswerButton(
              icon: Icons.close,
              label: 'Not done',
              color: TaskColors.notDone,
              onTap: _unlessBusy(_tapNotDone),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton(
            onPressed: _unlessBusy(_tapSkip),
            child: Text('Skip for now', style: AppTheme.handwriting(size: 16, color: AppColors.inkLight)),
          ),
          if (remaining >= 2)
            TextButton(
              onPressed: _unlessBusy(_tapAllDone),
              child: Text('Everything done', style: AppTheme.handwriting(size: 16, color: TaskColors.done)),
            ),
        ],
      ),
      const SizedBox(height: 16),
      _buildMic(),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items);
  }

  Widget _buildPartialStage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildProgress(),
        const SizedBox(height: 16),
        _buildTaskCard('How much did you do?'),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.paperDark,
            borderRadius: BorderRadius.circular(10),
          ),
          child: TextField(
            controller: noteController,
            autofocus: true,
            minLines: 1,
            maxLines: 3,
            cursorColor: AppColors.leather,
            style: AppTheme.handwriting(size: 18),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: 'e.g. 3 of 5 problems',
              hintStyle: AppTheme.handwriting(size: 17, color: AppColors.line),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _tapSaveNote,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.leather,
            foregroundColor: AppColors.paper,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          child: Text('Save', style: AppTheme.heading(size: 16, color: AppColors.paper)),
        ),
      ],
    );
  }

  Widget _buildMoveStage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildProgress(),
        const SizedBox(height: 16),
        _buildTaskCard('Move it to ${_nextPlanLabel()}?'),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: BigAnswerButton(
                icon: Icons.arrow_forward,
                label: 'Yes, move it',
                color: AppColors.leather,
                onTap: _tapMoveYes,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: BigAnswerButton(
                icon: Icons.block,
                label: 'No',
                color: AppColors.inkLight,
                onTap: _tapMoveNo,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryStage() {
    int percent = 0;
    if (finalTotal > 0) {
      percent = (finalScore / finalTotal * 100).round();
    }

    List<String> lines = [
      '$doneCount done, $partialCount partly, $notDoneCount not done',
    ];
    if (skippedCount > 0) {
      lines.add('$skippedCount skipped for now');
    }
    if (movedCount > 0) {
      lines.add('$movedCount moved to ${_nextPlanLabel()}');
    }

    List<Widget> lineWidgets = [];
    for (int i = 0; i < lines.length; i++) {
      lineWidgets.add(
        Text(
          lines[i],
          textAlign: TextAlign.center,
          style: AppTheme.handwriting(size: 18, color: AppColors.inkLight),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        const Icon(Icons.check_circle, size: 72, color: TaskColors.done),
        const SizedBox(height: 12),
        Text(
          'Check-in complete',
          textAlign: TextAlign.center,
          style: AppTheme.heading(size: 22),
        ),
        const SizedBox(height: 8),
        Text(
          '$percent%',
          textAlign: TextAlign.center,
          style: AppTheme.heading(size: 44, color: TaskColors.forPercent(percent / 100)),
        ),
        const SizedBox(height: 8),
        ...lineWidgets,
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _openPlan,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.leather,
            foregroundColor: AppColors.paper,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          child: Text(
            'Plan ${_nextPlanLabel()}',
            style: AppTheme.heading(size: 16, color: AppColors.paper),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _close,
          child: Text('Close', style: AppTheme.heading(size: 16, color: AppColors.leather)),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.leather));
    }

    Widget stageWidget;
    if (stage == CheckInStage.summary) {
      stageWidget = _buildSummaryStage();
    } else if (tasks.isEmpty) {
      stageWidget = const SizedBox.shrink();
    } else if (stage == CheckInStage.partialNote) {
      stageWidget = _buildPartialStage();
    } else if (stage == CheckInStage.moveQuestion) {
      stageWidget = _buildMoveStage();
    } else {
      stageWidget = _buildQuestionStage();
    }

    List<Widget> items = [
      Text(
        DateFormat('EEEE, d MMMM').format(DateTime.parse(widget.date)),
        style: AppTheme.heading(size: 16, color: AppColors.inkLight),
      ),
      const SizedBox(height: 12),
      stageWidget,
    ];

    if (message.isNotEmpty) {
      items.add(const SizedBox(height: 12));
      items.add(
        Text(message, style: AppTheme.handwriting(size: 15, color: AppColors.red)),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: items),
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
        title: Text('Check-in', style: AppTheme.heading(size: 20)),
        actions: [
          IconButton(
            icon: Icon(voiceOn ? Icons.volume_up : Icons.volume_off),
            color: AppColors.leather,
            tooltip: 'Read questions aloud',
            onPressed: _toggleVoice,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }
}