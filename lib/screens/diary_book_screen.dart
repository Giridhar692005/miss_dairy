import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/diary_database.dart';
import '../models/diary_entry.dart';
import '../theme/app_theme.dart';

class DiaryBookScreen extends StatefulWidget {
  const DiaryBookScreen({super.key});

  @override
  State<DiaryBookScreen> createState() => _DiaryBookScreenState();
}

class _DiaryBookScreenState extends State<DiaryBookScreen>
    with SingleTickerProviderStateMixin {
  static const String _bookmarkKey = 'bookmarked_diary_date';

  final DiaryDatabase _db = DiaryDatabase();
  final PageController _pageController = PageController();
  List<DiaryEntry> _entries = [];
  String? _bookmarkedDate;
  int _currentPage = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadBook();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadBook() async {
    try {
      final results = await _db.getDiaryEntries();
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _entries = results;
        _bookmarkedDate = prefs.getString(_bookmarkKey);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('Could not open your diary: $e');
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.ink,
        content: Text(
          text,
          style: AppTheme.handwriting(size: 15, color: AppColors.paper),
        ),
      ),
    );
  }

  Future<void> _toggleBookmark() async {
    if (_entries.isEmpty) return;
    final date = _entries[_currentPage].date;
    final prefs = await SharedPreferences.getInstance();
    final next = _bookmarkedDate == date ? null : date;

    if (next == null) {
      await prefs.remove(_bookmarkKey);
    } else {
      await prefs.setString(_bookmarkKey, next);
    }

    if (!mounted) return;
    setState(() => _bookmarkedDate = next);
    _message(next == null ? 'Bookmark removed' : 'Page bookmarked');
  }

  void _openBookmark() {
    if (_bookmarkedDate == null) {
      _message('You have not bookmarked a page yet');
      return;
    }
    _goToDate(_bookmarkedDate!);
  }

  Future<void> _chooseDate() async {
    if (_entries.isEmpty) return;
    final first = DateTime.parse(_entries.first.date);
    final last = DateTime.parse(_entries.last.date);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(_entries[_currentPage].date),
      firstDate: first,
      lastDate: last,
      helpText: 'Go to a diary date',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.leather,
            onPrimary: AppColors.paper,
            surface: AppColors.paper,
            onSurface: AppColors.ink,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      _goToDate(DateFormat('yyyy-MM-dd').format(picked));
    }
  }

  void _goToDate(String date) {
    final index = _entries.indexWhere((entry) => entry.date == date);
    if (index < 0) {
      _message('There is no diary page for that date');
      return;
    }
    final spread = index ~/ 2;
    _pageController.animateToPage(
      spread,
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
    );
    setState(() => _currentPage = spread * 2);
  }

  void _changePage(int delta) {
    final spreadCount = (_entries.length / 2).ceil();
    final target = (_currentPage ~/ 2 + delta).clamp(0, spreadCount - 1).toInt();
    if (target == _currentPage ~/ 2) return;
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
    );
  }

  Widget _buildPage(DiaryEntry entry) {
    final date = DateTime.parse(entry.date);
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 12, 10, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF6EA),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 14,
            offset: Offset(3, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _BookLinesPainter(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(30, 24, 14, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateFormat('EEEE').format(date),
                    style: AppTheme.handwriting(
                      size: 16,
                      color: AppColors.inkLight,
                    ),
                  ),
                  Text(
                    DateFormat('d MMMM yyyy').format(date),
                    style: AppTheme.heading(size: 16, color: AppColors.leather),
                  ),
                  const SizedBox(height: 24),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Text(
                        entry.diaryEntry.trim(),
                        style: AppTheme.handwriting(size: 15),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              left: 32,
              child: Container(width: 1.4, color: const Color(0x55B04A3C)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpread(int spread) {
    final leftIndex = spread * 2;
    final rightIndex = leftIndex + 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 14),
      child: Row(
        children: [
          Expanded(
            child: _buildPage(_entries[leftIndex]),
          ),
          Container(
            width: 8,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFBBA987), Color(0x55FFFFFF), Color(0xFFBBA987)],
              ),
            ),
          ),
          Expanded(
            child: rightIndex < _entries.length
                ? _buildPage(_entries[rightIndex])
                : Container(
                    margin: const EdgeInsets.fromLTRB(10, 12, 10, 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBF6EA),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Center(
                      child: Text('Miss Dairy', style: AppTheme.heading(size: 20)),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedSpread(int index) {
    return AnimatedBuilder(
      animation: _pageController,
      builder: (context, child) {
        final page = _pageController.hasClients
            ? (_pageController.page ?? (_currentPage ~/ 2).toDouble())
            : (_currentPage ~/ 2).toDouble();
        final difference = (page - index).clamp(-1.0, 1.0).toDouble();
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateY(difference * 0.20);
        return Transform(
          alignment: difference >= 0 ? Alignment.centerLeft : Alignment.centerRight,
          transform: matrix,
          child: child,
        );
      },
      child: _buildSpread(index),
    );
  }

  Widget _buildAnimatedPage(int index) {
    return AnimatedBuilder(
      animation: _pageController,
      builder: (context, child) {
        double page = _pageController.hasClients
            ? (_pageController.page ?? _currentPage.toDouble())
            : _currentPage.toDouble();
        final difference = (page - index).clamp(-1.0, 1.0).toDouble();
        final angle = difference * 0.42;
        final alignment = difference > 0
            ? Alignment.centerLeft
            : Alignment.centerRight;

        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateY(angle);

        return Transform(
          alignment: alignment,
          transform: matrix,
          child: child,
        );
      },
      child: _buildPage(_entries[index]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPages = _entries.isNotEmpty;
    final isBookmarked = hasPages &&
        _bookmarkedDate == _entries[_currentPage].date;

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        elevation: 0,
        title: Text('My Diary', style: AppTheme.heading(size: 22)),
        actions: [
          IconButton(
            tooltip: 'Go to bookmarked page',
            onPressed: _openBookmark,
            icon: Icon(
              Icons.bookmark,
              color: _bookmarkedDate == null
                  ? AppColors.inkLight
                  : AppColors.leather,
            ),
          ),
          IconButton(
            tooltip: 'Go to date',
            onPressed: hasPages ? _chooseDate : null,
            icon: const Icon(Icons.calendar_month_outlined),
          ),
          IconButton(
            tooltip: 'Exit book',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.leather),
            )
          : !hasPages
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'Your diary is waiting for its first page.',
                      textAlign: TextAlign.center,
                      style: AppTheme.handwriting(
                        size: 21,
                        color: AppColors.inkLight,
                      ),
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: (_entries.length / 2).ceil(),
                        onPageChanged: (index) {
                          setState(() => _currentPage = index * 2);
                        },
                        itemBuilder: (context, index) =>
                            _buildAnimatedSpread(index),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            tooltip: 'Previous page',
                            onPressed: _currentPage > 0
                                ? () => _changePage(-1)
                                : null,
                            icon: const Icon(Icons.chevron_left, size: 32),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: isBookmarked
                                    ? 'Remove bookmark'
                                    : 'Bookmark this page',
                                onPressed: _toggleBookmark,
                                icon: Icon(
                                  isBookmarked
                                      ? Icons.bookmark
                                      : Icons.bookmark_border,
                                  color: AppColors.leather,
                                  size: 27,
                                ),
                              ),
                              Text(
                                'Pages ' + (_currentPage + 1).toString() + '–' +
                                    ((_currentPage + 2).clamp(1, _entries.length)).toString() +
                                    ' of ' + _entries.length.toString(),
                                style: AppTheme.handwriting(
                                  size: 14,
                                  color: AppColors.inkLight,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            tooltip: 'Next page',
                            onPressed: _currentPage < _entries.length - 1
                                ? () => _changePage(1)
                                : null,
                            icon: const Icon(Icons.chevron_right, size: 32),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _BookLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = AppColors.line
      ..strokeWidth = 0.8;
    for (double y = 62; y < size.height; y += 36) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
