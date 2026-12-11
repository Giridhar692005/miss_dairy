import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../database/diary_database.dart';
import '../models/diary_entry.dart';
import '../services/diary_generation_service.dart';
import '../services/transcription_service.dart';
import '../theme/app_theme.dart';
import '../widgets/done_dialog.dart';
import '../widgets/ruled_paper.dart';
import '../services/language_preference_service.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;


class DateScreen extends StatefulWidget {
  final String date; // "2026-12-09"

  const DateScreen({super.key, required this.date});

  @override
  State<DateScreen> createState() => _DateScreenState();
}

class _DateScreenState extends State<DateScreen> {
  DiaryDatabase db = DiaryDatabase();
  TranscriptionService transcriptionService = TranscriptionService();
  DiaryGenerationService diaryGenerationService = DiaryGenerationService();
  AudioRecorder recorder = AudioRecorder();

  DiaryEntry? existingEntry;
  bool isLoading = true;
  bool isRecording = false;
  bool isTranscribing = false;
  bool isGeneratingDiary = false;
  bool showTranscript = false;
  bool isDeleted = false;
  String detectedLanguage = '';

  // Used to skip saving when nothing actually changed
  String lastSavedTranscript = '';
  String lastSavedDiary = '';

  Timer? saveTimer;
  TextEditingController transcriptController = TextEditingController();
  TextEditingController diaryEntryController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadEntry();
  }

  @override
  void dispose() {
    saveTimer?.cancel();
    recorder.dispose();
    transcriptController.dispose();
    diaryEntryController.dispose();
    super.dispose();
  }

  Future<void> _loadEntry() async {
    DiaryEntry? entry = await db.getEntryByDate(widget.date);
    if (!mounted) return;

    setState(() {
      existingEntry = entry;
      if (entry != null) {
        transcriptController.text = entry.transcript;
        diaryEntryController.text = entry.diaryEntry;
        lastSavedTranscript = entry.transcript.trim();
        lastSavedDiary = entry.diaryEntry.trim();
      }
      // Show the raw words only while there is no diary yet
      showTranscript = transcriptController.text.trim().isNotEmpty &&
          diaryEntryController.text.trim().isEmpty;
      isLoading = false;
    });

    // Start listening only after the saved text is loaded,
    // so loading itself does not trigger a save
    transcriptController.addListener(_onTextChanged);
    diaryEntryController.addListener(_onTextChanged);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.ink,
        content: Text(
          message,
          style: AppTheme.handwriting(size: 16, color: AppColors.paper),
        ),
      ),
    );
  }

  // ---------- Auto-save ----------

  void _onTextChanged() {
    saveTimer?.cancel();
    saveTimer = Timer(const Duration(seconds: 1), _saveEntry);
  }

  Future<void> _saveEntry() async {
    if (isDeleted) return;

    // Read everything before the first await, so this is safe
    // even if the screen is closing
    String transcript = transcriptController.text.trim();
    String diary = diaryEntryController.text.trim();

    if (transcript.isEmpty && diary.isEmpty) return;
    if (transcript == lastSavedTranscript && diary == lastSavedDiary) return;

    lastSavedTranscript = transcript;
    lastSavedDiary = diary;

    String language = 'en';
    if (detectedLanguage.isNotEmpty) {
      language = detectedLanguage;
    } else if (existingEntry != null) {
      language = existingEntry!.language;
    }

    String now = DateTime.now().toIso8601String();
    DiaryEntry entry = DiaryEntry(
      date: widget.date,
      transcript: transcript,
      diaryEntry: diary,
      summary: existingEntry?.summary ?? '',
      language: language,
      createdAt: existingEntry?.createdAt ?? now,
      updatedAt: now,
    );

    await db.saveEntry(entry);

    if (!mounted) return;
    setState(() {
      existingEntry = entry;
    });
  }

  Future<void> _onPopInvoked(bool didPop, Object? result) async {
    if (didPop) return;
    saveTimer?.cancel();
    await _saveEntry();
    if (!mounted) return;
    Navigator.pop(context);
  }

  Future<void> _deleteEntry() async {
    saveTimer?.cancel();
    isDeleted = true;
    await db.deleteEntry(widget.date);
    if (!mounted) return;
    Navigator.pop(context);
  }

  // ---------- Recording and transcription ----------

  Future<void> _toggleRecording() async {
    if (isRecording) {
      await _stopAndTranscribe();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    bool allowed = await recorder.hasPermission();
    if (!allowed) {
      if (!mounted) return;
      _showMessage('Microphone permission denied');
      return;
    }

    Directory folder = await getTemporaryDirectory();
    String path = p.join(folder.path, 'recording.m4a');

    await recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );

    if (!mounted) return;
    setState(() {
      isRecording = true;
    });
  }

Future<void> _stopAndTranscribe() async {
  String? path = await recorder.stop();

  if (!mounted) return;

  setState(() {
    isRecording = false;
    isTranscribing = true;
  });

  if (path == null) {
    setState(() => isTranscribing = false);
    _showMessage('Recording failed');
    return;
  }

  bool gotText = false;

  try {
    // 1. Get raw transcription from Whisper
    TranscriptionResult result =
        await transcriptionService.transcribe(path);

    if (result.text.trim().isEmpty) {
      throw Exception('No speech detected');
    }

    if (!mounted) return;

    // 2. Get user's preferred writing language
    final language =
        await LanguagePreferenceService().getLanguage();

    // 3. Convert transcript using Gemini
    final formatUrl = Uri.parse(
      TranscriptionService.serverUrl,
    ).replace(path: '/format-transcript');

    final response = await http.post(
      formatUrl,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'transcript': result.text,
        'language': language,
      }),
    ).timeout(const Duration(seconds: 120));

    if (response.statusCode != 200) {
      throw Exception('Formatting failed: ${response.body}');
    }

    final data = jsonDecode(response.body);
    final String formattedText = data['transcript'];

    if (formattedText.trim().isEmpty) {
      throw Exception('Gemini returned an empty transcript');
    }

    // 4. Add formatted transcript to the text field
    String oldText = transcriptController.text.trim();

    if (oldText.isEmpty) {
      transcriptController.text = formattedText;
    } else {
      transcriptController.text = '$oldText $formattedText';
    }

    detectedLanguage = result.language;
    gotText = true;

  } catch (e) {
    debugPrint('Transcription/formatting error: $e');

    if (!mounted) return;

    _showMessage('Processing failed: $e');

  } finally {
    if (mounted) {
      setState(() {
        isTranscribing = false;

        if (gotText) {
          showTranscript = true;
        }
      });
    }
  }

  if (gotText && mounted) {
    await _saveEntry();
    await _askIfDone();
  }
}
  // ---------- "Is that everything?" and diary generation ----------

  Widget _buildDoneDialog(BuildContext context) {
    bool hasDiary = diaryEntryController.text.trim().isNotEmpty;
    return DoneDialog(hasDiary: hasDiary);
  }

  Future<void> _askIfDone() async {
    if (!mounted) return;
    bool? isDone = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: _buildDoneDialog,
    );

    if (isDone == true) {
      await _generateDiary();
    }
  }

  Future<void> _generateDiary() async {
    String transcript = transcriptController.text.trim();

    if (transcript.isEmpty) {
      _showMessage('Record or write something first');
      return;
    }

    setState(() {
      isGeneratingDiary = true;
    });

    final String language =
    await LanguagePreferenceService().getLanguage();

    try {
      String generated = await diaryGenerationService.generateDiaryEntry(
        transcript: transcript,
        language: language,
      );

      if (!mounted) return;
      setState(() {
        diaryEntryController.text = generated;
        showTranscript = false;
      });
      await _saveEntry();
    } catch (e) {
      if (!mounted) return;
      _showMessage('Diary generation failed: $e');
      debugPrint('Gemini error: $e');
    } finally {
      if (mounted) {
        setState(() {
          isGeneratingDiary = false;
        });
      }
    }
  }

  void _toggleTranscript() {
    setState(() {
      showTranscript = !showTranscript;
    });
  }

  // ---------- UI ----------

  Widget _buildTranscriptBox(bool isBusy) {
    bool hasWords = transcriptController.text.trim().isNotEmpty;

    List<Widget> headerItems = [
      Expanded(
        child: Text(
          'What I said',
          style: AppTheme.heading(size: 14, color: AppColors.inkLight),
        ),
      ),
    ];

    if (hasWords) {
      headerItems.add(
        IconButton(
          icon: const Icon(Icons.auto_awesome, size: 20),
          color: AppColors.leather,
          tooltip: 'Rewrite my diary',
          onPressed: isBusy ? null : _askIfDone,
        ),
      );
    }

    headerItems.add(
      Icon(
        showTranscript ? Icons.expand_less : Icons.expand_more,
        color: AppColors.inkLight,
      ),
    );

    List<Widget> boxItems = [
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleTranscript,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
          child: Row(children: headerItems),
        ),
      ),
    ];

    if (showTranscript) {
      boxItems.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: TextField(
            controller: transcriptController,
            maxLines: null,
            minLines: 3,
            cursorColor: AppColors.leather,
            style: AppTheme.handwriting(size: 17, color: AppColors.inkLight),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: 'Your words will appear here...',
              hintStyle: AppTheme.handwriting(size: 17, color: AppColors.line),
            ),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.paperDark,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(children: boxItems),
    );
  }

  @override
  Widget build(BuildContext context) {
    DateTime day = DateTime.parse(widget.date);
    String dayNumber = DateFormat('d').format(day);
    String weekday = DateFormat('EEEE').format(day);
    String monthYear = DateFormat('MMMM yyyy').format(day);
    bool isBusy = isTranscribing || isGeneratingDiary;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _onPopInvoked,
      child: Scaffold(
        backgroundColor: AppColors.paper,
        appBar: AppBar(
          backgroundColor: AppColors.paper,
          foregroundColor: AppColors.ink,
          elevation: 0,
          actions: [
            if (existingEntry != null)
              IconButton(
                icon: const Icon(Icons.delete_outline),
                color: AppColors.red,
                onPressed: _deleteEntry,
              ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          backgroundColor: isRecording ? AppColors.red : AppColors.leather,
          foregroundColor: AppColors.paper,
          shape: const CircleBorder(),
          onPressed: isBusy ? null : _toggleRecording,
          child: Icon(isRecording ? Icons.stop : Icons.mic),
        ),
        body: isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.leather),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          dayNumber,
                          style: AppTheme.heading(
                            size: 56,
                            color: AppColors.leather,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              weekday,
                              style: AppTheme.handwriting(size: 20),
                            ),
                            Text(
                              monthYear,
                              style: AppTheme.heading(
                                size: 16,
                                color: AppColors.inkLight,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (isRecording)
                      Text(
                        'Recording... tap stop when done',
                        style: AppTheme.handwriting(
                          size: 16,
                          color: AppColors.red,
                        ),
                      ),
                    if (isTranscribing)
                      Text(
                        'Writing down your words...',
                        style: AppTheme.handwriting(
                          size: 16,
                          color: AppColors.inkLight,
                        ),
                      ),
                    if (isGeneratingDiary)
                      Text(
                        'Writing your diary...',
                        style: AppTheme.handwriting(
                          size: 16,
                          color: AppColors.inkLight,
                        ),
                      ),
                    const SizedBox(height: 8),
                    RuledPaper(
                      controller: diaryEntryController,
                      hintText: 'Tap the mic and tell me about your day...',
                    ),
                    const SizedBox(height: 20),
                    _buildTranscriptBox(isBusy),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
      ),
    );
  }
}