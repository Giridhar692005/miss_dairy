import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../database/diary_database.dart';
import '../models/diary_entry.dart';
import '../services/transcription_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ruled_paper.dart';
import '../services/diary_generation_service.dart';

class DateScreen extends StatefulWidget {
  final String date; // "2026-12-09"

  const DateScreen({super.key, required this.date});

  @override
  State<DateScreen> createState() => _DateScreenState();
}

class _DateScreenState extends State<DateScreen> {
  DiaryDatabase db = DiaryDatabase();
  TranscriptionService transcriptionService = TranscriptionService();
  AudioRecorder recorder = AudioRecorder();
  DiaryGenerationService diaryGenerationService =
    DiaryGenerationService();

  DiaryEntry? existingEntry;
  bool isLoading = true;
  bool isRecording = false;
  bool isTranscribing = false;
  String detectedLanguage = '';

  TextEditingController summaryController = TextEditingController();
  TextEditingController transcriptController = TextEditingController();
  TextEditingController diaryEntryController = TextEditingController();

bool isGeneratingDiary = false;

  @override
  void initState() {
    super.initState();
    _loadEntry();
  }

  @override
  void dispose() {
    recorder.dispose();
    summaryController.dispose();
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
        summaryController.text = entry.summary;
        transcriptController.text = entry.transcript;
        diaryEntryController.text = entry.diaryEntry;
      }
      isLoading = false;
    });
  }

    void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.ink,
        content: Text(message, style: AppTheme.handwriting(size: 16, color: AppColors.paper)),
      ),
    );
  }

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
    });

    if (path == null) {
      _showMessage('Recording failed');
      return;
    }

    setState(() {
      isTranscribing = true;
    });
     debugPrint('Sending $path to ${TranscriptionService.serverUrl}');
    try {
      TranscriptionResult result = await transcriptionService.transcribe(path);
      if (!mounted) return;

      String oldText = transcriptController.text.trim();
      if (oldText.isEmpty) {
        transcriptController.text = result.text;
      } else {
        transcriptController.text = '$oldText ${result.text}';
      }
      detectedLanguage = result.language;
    } catch (e) {
      debugPrint('Transcription error: $e');
      if (!mounted) return;
      _showMessage('Transcription failed: $e');
    }

    if (!mounted) return;
    setState(() {
      isTranscribing = false;
    });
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

  try {
    String generatedEntry =
        await diaryGenerationService.generateDiaryEntry(
      transcript: transcript,
      language: existingEntry?.language ??
          (detectedLanguage.isNotEmpty ? detectedLanguage : 'auto'),
    );

    if (!mounted) return;

    setState(() {
      diaryEntryController.text = generatedEntry;
    });

    _showMessage('Your diary entry is ready!');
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
  Future<void> _saveEntry() async {
    String transcript = transcriptController.text.trim();
    String summary = summaryController.text.trim();

    if (transcript.isEmpty) {
      _showMessage('Write or record something first');
      return;
    }

    String language = existingEntry?.language ?? 'en';
    if (detectedLanguage.isNotEmpty) {
      language = detectedLanguage;
    }

    String now = DateTime.now().toIso8601String();
    DiaryEntry entry = DiaryEntry(
      date: widget.date,
      transcript: transcript,
      diaryEntry: diaryEntryController.text.trim(),
      summary: summary,
      language: language,
      createdAt: existingEntry?.createdAt ?? now,
      updatedAt: now,
    );

    await db.saveEntry(entry);
    if (!mounted) return;
    Navigator.pop(context);
  }

  Future<void> _deleteEntry() async {
    await db.deleteEntry(widget.date);
    if (!mounted) return;
    Navigator.pop(context);
  }

    @override
  Widget build(BuildContext context) {
    DateTime day = DateTime.parse(widget.date);
    String dayNumber = DateFormat('d').format(day);
    String weekday = DateFormat('EEEE').format(day);
    String monthYear = DateFormat('MMMM yyyy').format(day);

    return Scaffold(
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
        onPressed: isTranscribing ? null : _toggleRecording,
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
                          Text(weekday, style: AppTheme.handwriting(size: 20)),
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
                      style: AppTheme.handwriting(size: 16, color: AppColors.red),
                    ),
                  if (isTranscribing)
                    Text(
                      'Writing it down...',
                      style: AppTheme.handwriting(
                        size: 16,
                        color: AppColors.inkLight,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.paperDark,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'In short',
                          style: AppTheme.heading(
                            size: 14,
                            color: AppColors.inkLight,
                          ),
                        ),
                        TextField(
                          controller: summaryController,
                          maxLines: 3,
                          minLines: 1,
                          cursorColor: AppColors.leather,
                          style: AppTheme.handwriting(size: 18),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: 'One line about your day...',
                            hintStyle: AppTheme.handwriting(
                              size: 18,
                              color: AppColors.line,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  RuledPaper(controller: transcriptController),
                  const SizedBox(height: 16),

SizedBox(
  width: double.infinity,
  child: ElevatedButton.icon(
    onPressed: isGeneratingDiary ? null : _generateDiary,
    icon: isGeneratingDiary
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.paper,
            ),
          )
        : const Icon(Icons.auto_awesome),
    label: Text(
      isGeneratingDiary ? 'Writing your diary...' : 'Generate Diary',
      style: AppTheme.heading(
        size: 16,
        color: AppColors.paper,
      ),
    ),
    style: ElevatedButton.styleFrom(
      backgroundColor: AppColors.leather,
      foregroundColor: AppColors.paper,
      padding: const EdgeInsets.symmetric(vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
    ),
  ),
),

Container(
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: AppColors.paperDark,
    borderRadius: BorderRadius.circular(10),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Your Diary',
        style: AppTheme.heading(
          size: 18,
          color: AppColors.leather,
        ),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: diaryEntryController,
        maxLines: null,
        minLines: 6,
        cursorColor: AppColors.leather,
        style: AppTheme.handwriting(size: 18),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: 'Your Gemini-generated diary will appear here...',
          hintStyle: AppTheme.handwriting(
            size: 16,
            color: AppColors.line,
          ),
        ),
      ),
    ],
  ),
),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saveEntry,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.leather,
                        foregroundColor: AppColors.paper,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'Save page',
                        style: AppTheme.heading(size: 16, color: AppColors.paper),
                      ),
                    ),
                  ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }
}