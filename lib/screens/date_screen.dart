import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/diary_database.dart';
import '../models/diary_entry.dart';

class DateScreen extends StatefulWidget {
  final String date; // "2026-12-09"

  const DateScreen({super.key, required this.date});

  @override
  State<DateScreen> createState() => _DateScreenState();
}

class _DateScreenState extends State<DateScreen> {
  DiaryDatabase db = DiaryDatabase();
  DiaryEntry? existingEntry;
  bool isLoading = true;
  TextEditingController summaryController = TextEditingController();
  TextEditingController transcriptController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadEntry();
  }

  @override
  void dispose() {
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

  Future<void> _saveEntry() async {
    String transcript = transcriptController.text.trim();
    String summary = summaryController.text.trim();

    if (transcript.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write something first')),
      );
      return;
    }

    String now = DateTime.now().toIso8601String();
    DiaryEntry entry = DiaryEntry(
      date: widget.date,
      transcript: transcript,
      summary: summary,
      language: existingEntry?.language ?? 'en',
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
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                ],
              ),
            ),
    );
  }
}