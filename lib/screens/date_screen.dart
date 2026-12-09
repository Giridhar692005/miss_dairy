import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../database/diary_database.dart';
import '../models/diary_entry.dart';
import '../services/transcription_service.dart';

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

  DiaryEntry? existingEntry;
  bool isLoading = true;
  bool isRecording = false;
  bool isTranscribing = false;
  String detectedLanguage = '';

  TextEditingController summaryController = TextEditingController();
  TextEditingController transcriptController = TextEditingController();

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
      }
      isLoading = false;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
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

  String _titleText() {
    DateTime day = DateTime.parse(widget.date);
    return DateFormat('EEEE, d MMMM yyyy').format(day);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titleText()),
        actions: [
          if (existingEntry != null)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _deleteEntry,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: isTranscribing ? null : _toggleRecording,
        child: Icon(isRecording ? Icons.stop : Icons.mic),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isRecording) const Text('Recording... tap stop when done'),
                  if (isTranscribing) const Text('Transcribing...'),
                  const Text('Summary'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: summaryController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Transcript'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: transcriptController,
                    maxLines: 10,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saveEntry,
                      child: const Text('Save'),
                    ),
                  ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }
}