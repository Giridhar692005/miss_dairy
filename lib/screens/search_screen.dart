import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/diary_database.dart';
import '../models/diary_entry.dart';
import '../theme/app_theme.dart';
import 'date_screen.dart';

class SearchResultTile extends StatelessWidget {
  final DiaryEntry entry;
  final void Function(String) onOpen;

  const SearchResultTile({super.key, required this.entry, required this.onOpen});

  void _handleTap() {
    onOpen(entry.date);
  }

  @override
  Widget build(BuildContext context) {
    String title = DateFormat('d MMM yyyy').format(DateTime.parse(entry.date));

    List<Widget> lines = [
      Text(title, style: AppTheme.heading(size: 15, color: AppColors.leather)),
    ];

    if (entry.summary.isNotEmpty) {
      lines.add(const SizedBox(height: 4));
      lines.add(Text(entry.summary, style: AppTheme.handwriting(size: 18)));
    }

    lines.add(const SizedBox(height: 4));
    lines.add(
      Text(
        entry.transcript,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTheme.handwriting(size: 16, color: AppColors.inkLight),
      ),
    );

    return GestureDetector(
      onTap: _handleTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFBF6EA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: lines,
        ),
      ),
    );
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  DiaryDatabase db = DiaryDatabase();
  TextEditingController controller = TextEditingController();
  List<DiaryEntry> results = [];
  String lastQuery = '';
  bool hasSearched = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String text) async {
    String query = text.trim();
    lastQuery = query;

    if (query.isEmpty) {
      setState(() {
        results = [];
        hasSearched = false;
      });
      return;
    }

    List<DiaryEntry> found = await db.searchEntries(query);
    if (!mounted) return;
    // If the user kept typing, a newer search is already running
    if (query != lastQuery) return;

    setState(() {
      results = found;
      hasSearched = true;
    });
  }

  void _onQueryChanged(String text) {
    _runSearch(text);
  }

  Future<void> _openEntry(String date) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (BuildContext context) {
          return DateScreen(date: date);
        },
      ),
    );
    // The entry may have been edited or deleted
    _runSearch(controller.text);
  }

  Widget _buildResult(BuildContext context, int index) {
    return SearchResultTile(entry: results[index], onOpen: _openEntry);
  }

  Widget _buildMessage(String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppTheme.handwriting(size: 18, color: AppColors.inkLight),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (controller.text.trim().isEmpty) {
      return _buildMessage('Search your diary.\nTry a word, a name or a place.');
    }
    if (hasSearched && results.isEmpty) {
      return _buildMessage('No pages found.');
    }
    return ListView.builder(
      itemCount: results.length,
      itemBuilder: _buildResult,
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
        title: TextField(
          controller: controller,
          autofocus: true,
          onChanged: _onQueryChanged,
          cursorColor: AppColors.leather,
          style: AppTheme.handwriting(size: 20),
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: 'Search your diary...',
            hintStyle: AppTheme.handwriting(size: 20, color: AppColors.line),
          ),
        ),
      ),
      body: _buildBody(),
    );
  }
}
