import 'package:flutter/material.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';

const int pinLength = 4;

enum PinMode { unlock, create }

class PinKey extends StatelessWidget {
  final String label;
  final void Function(String) onTap;

  const PinKey({super.key, required this.label, required this.onTap});

  void _handleTap() {
    onTap(label);
  }

  @override
  Widget build(BuildContext context) {
    if (label == '') {
      return const SizedBox(width: 80, height: 80);
    }

    Widget content;
    if (label == '<') {
      content = const Icon(Icons.backspace_outlined, color: AppColors.ink);
    } else {
      content = Text(label, style: AppTheme.heading(size: 28));
    }

    return Padding(
      padding: const EdgeInsets.all(8),
      child: SizedBox(
        width: 64,
        height: 64,
        child: TextButton(
          onPressed: _handleTap,
          style: TextButton.styleFrom(
            shape: const CircleBorder(),
            backgroundColor: AppColors.paperDark,
          ),
          child: content,
        ),
      ),
    );
  }
}

class PinScreen extends StatefulWidget {
  final PinMode mode;
  final VoidCallback? onDone;

  const PinScreen({super.key, required this.mode, this.onDone});

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  LockService lockService = LockService();
  String entered = '';
  String firstEntry = '';
  String message = '';
  bool isBusy = false;
  int failedAttempts = 0;
  DateTime? lockedUntil;

  void _onKey(String key) {
    if (isBusy) return;

    if (key == '<') {
      if (entered.isNotEmpty) {
        setState(() {
          entered = entered.substring(0, entered.length - 1);
        });
      }
      return;
    }

    if (entered.length >= pinLength) return;

    setState(() {
      entered = entered + key;
      message = '';
    });

    if (entered.length == pinLength) {
      _submit();
    }
  }

  Future<void> _submit() async {
    isBusy = true;
    if (widget.mode == PinMode.unlock) {
      await _submitUnlock();
    } else {
      await _submitCreate();
    }
    isBusy = false;
  }

  Future<void> _submitUnlock() async {
    if (lockedUntil != null && DateTime.now().isBefore(lockedUntil!)) {
      setState(() {
        entered = '';
        message = 'Too many tries. Wait a little.';
      });
      return;
    }

    bool correct = await lockService.verifyPin(entered);
    if (!mounted) return;

    if (correct) {
      failedAttempts = 0;
      if (widget.onDone != null) {
        widget.onDone!();
      }
      return;
    }

    failedAttempts = failedAttempts + 1;
    String newMessage = 'Wrong PIN';
    if (failedAttempts >= 5) {
      lockedUntil = DateTime.now().add(const Duration(seconds: 30));
      failedAttempts = 0;
      newMessage = 'Too many tries. Try again in 30 seconds.';
    }
    setState(() {
      entered = '';
      message = newMessage;
    });
  }

  Future<void> _submitCreate() async {
    if (firstEntry.isEmpty) {
      setState(() {
        firstEntry = entered;
        entered = '';
      });
      return;
    }

    if (entered != firstEntry) {
      setState(() {
        firstEntry = '';
        entered = '';
        message = 'PINs did not match. Start again.';
      });
      return;
    }

    await lockService.setPin(entered);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  String _title() {
    if (widget.mode == PinMode.unlock) {
      return 'This diary is locked';
    }
    if (firstEntry.isEmpty) {
      return 'Choose a $pinLength-digit PIN';
    }
    return 'Enter it again to confirm';
  }

  Widget _buildDots() {
    List<Widget> dots = [];
    for (int i = 0; i < pinLength; i++) {
      bool filled = i < entered.length;
      dots.add(
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? AppColors.leather : Colors.transparent,
            border: Border.all(color: AppColors.leather, width: 1.5),
          ),
        ),
      );
    }
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: dots);
  }

  Widget _buildPad() {
    List<List<String>> rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', '<'],
    ];

    List<Widget> rowWidgets = [];
    for (int r = 0; r < rows.length; r++) {
      List<Widget> keys = [];
      for (int c = 0; c < rows[r].length; c++) {
        keys.add(PinKey(label: rows[r][c], onTap: _onKey));
      }
      rowWidgets.add(
        Row(mainAxisAlignment: MainAxisAlignment.center, children: keys),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rowWidgets);
  }

  @override
  Widget build(BuildContext context) {
    PreferredSizeWidget? bar;
    if (widget.mode == PinMode.create) {
      bar = AppBar(
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        elevation: 0,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: bar,
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.menu_book, size: 64, color: AppColors.leather),
              const SizedBox(height: 16),
              Text(_title(), style: AppTheme.heading(size: 22)),
              const SizedBox(height: 24),
              _buildDots(),
              const SizedBox(height: 12),
              SizedBox(
                height: 24,
                child: Text(
                  message,
                  style: AppTheme.handwriting(size: 16, color: AppColors.red),
                ),
              ),
              const SizedBox(height: 12),
              _buildPad(),
            ],
          ),
        ),
      ),
    );
  }
}