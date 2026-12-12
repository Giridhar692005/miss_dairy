import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:page_flip_view/page_flip_view.dart';

import '../database/diary_database.dart';
import '../models/diary_entry.dart';
import '../theme/app_theme.dart';

class DiaryBookScreen extends StatefulWidget {
  const DiaryBookScreen({super.key});

  @override
  State<DiaryBookScreen> createState() => _DiaryBookScreenState();
}

class _DiaryBookScreenState extends State<DiaryBookScreen> {
  static const String _bookmarkKey = 'bookmarked_diary_date';

  final DiaryDatabase _db = DiaryDatabase();
  final PageFlipController _flipController = PageFlipController();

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
    _flipController.dispose();
    super.dispose();
  }

  // LOAD DIARY ENTRIES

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

      setState(() {
        _loading = false;
      });

      _message('Could not open your diary: $e');
    }
  }

  // SHOW MESSAGE

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.ink,
        content: Text(
          text,
          style: AppTheme.handwriting(
            size: 15,
            color: AppColors.paper,
          ),
        ),
      ),
    );
  }

  // BOOKMARK CURRENT PAGE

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

    setState(() {
      _bookmarkedDate = next;
    });

    _message(
      next == null ? 'Bookmark removed' : 'Page bookmarked',
    );
  }

  // OPEN BOOKMARKED PAGE

  void _openBookmark() {
    if (_bookmarkedDate == null) {
      _message('You have not bookmarked a page yet');
      return;
    }

    _goToDate(_bookmarkedDate!);
  }

  // SELECT DATE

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
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.leather,
              onPrimary: AppColors.paper,
              surface: AppColors.paper,
              onSurface: AppColors.ink,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      _goToDate(
        DateFormat('yyyy-MM-dd').format(picked),
      );
    }
  }

  // JUMP TO A PARTICULAR DIARY DATE

  void _goToDate(String date) {
    final index = _entries.indexWhere(
      (entry) => entry.date == date,
    );

    if (index < 0) {
      _message('There is no diary page for that date');
      return;
    }

    _flipController.jumpTo(index);

    setState(() {
      _currentPage = index;
    });
  }

  // PREVIOUS AND NEXT PAGE

  void _changePage(int delta) {
    if (delta > 0) {
      if (_currentPage < _entries.length - 1) {
        _flipController.next();
      }
    } else {
      if (_currentPage > 0) {
        _flipController.previous();
      }
    }
  }

  // BUILD INDIVIDUAL DIARY PAGE

  Widget _buildPage(DiaryEntry entry) {
    final date = DateTime.parse(entry.date);

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 12, 10, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF6EA),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: AppColors.line,
        ),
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
              padding: const EdgeInsets.fromLTRB(
                30,
                24,
                14,
                18,
              ),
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
                    style: AppTheme.heading(
                      size: 16,
                      color: AppColors.leather,
                    ),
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
              child: Container(
                width: 1.4,
                color: const Color(0x55B04A3C),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // MAIN SCREEN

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

        title: Text(
          'My Diary',
          style: AppTheme.heading(size: 22),
        ),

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
              child: CircularProgressIndicator(
                color: AppColors.leather,
              ),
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
                    // SINGLE PAGE CURL READER

                    Expanded(
                      child: PageFlipView(
                        controller: _flipController,
                        itemCount: _entries.length,

                        spread: false,
                        enableZoom: false,

                        flipDuration: const Duration(
                          milliseconds: 550,
                        ),

                        backsideOpacity: 0.12,

                        paperColor: const Color(0xFFFBF6EA),

                        onPageChanged: (index) {
                          setState(() {
                            _currentPage = index;
                          });
                        },

                        itemBuilder: (context, index) {
                          return _buildPage(_entries[index]);
                        },
                      ),
                    ),

                    // BOTTOM NAVIGATION CONTROLS

                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        18,
                        0,
                        18,
                        18,
                      ),

                      child: Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,

                        children: [
                          // PREVIOUS

                          IconButton(
                            tooltip: 'Previous page',

                            onPressed: _currentPage > 0
                                ? () => _changePage(-1)
                                : null,

                            icon: const Icon(
                              Icons.chevron_left,
                              size: 32,
                            ),
                          ),

                          // BOOKMARK AND PAGE NUMBER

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
                                'Page ${_currentPage + 1} of ${_entries.length}',

                                style: AppTheme.handwriting(
                                  size: 14,
                                  color: AppColors.inkLight,
                                ),
                              ),
                            ],
                          ),

                          // NEXT

                          IconButton(
                            tooltip: 'Next page',

                            onPressed: _currentPage < _entries.length - 1
                                ? () => _changePage(1)
                                : null,

                            icon: const Icon(
                              Icons.chevron_right,
                              size: 32,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

// RULED PAPER BACKGROUND

class _BookLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = AppColors.line
      ..strokeWidth = 0.8;

    for (double y = 62; y < size.height; y += 36) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}