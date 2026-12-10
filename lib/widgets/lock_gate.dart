import 'package:flutter/material.dart';
import '../screens/pin_screen.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';

class LockGate extends StatefulWidget {
  final Widget child;

  const LockGate({super.key, required this.child});

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  LockService lockService = LockService();
  bool isChecking = true;
  bool isLocked = false;
  DateTime? leftAt;

  // Seconds the app can be in the background before it locks again
  static const int graceSeconds = 15;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkAtStart();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

    Future<void> _checkAtStart() async {
    bool hasPin = false;
    try {
      hasPin = await lockService.hasPin();
      debugPrint('LOCK: hasPin = $hasPin');
    } catch (e) {
      debugPrint('LOCK: storage read failed: $e');
    }
    if (!mounted) return;
    setState(() {
      isLocked = hasPin;
      isChecking = false;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      leftAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      _checkOnResume();
    }
  }

  Future<void> _checkOnResume() async {
    if (leftAt == null) return;
    int seconds = DateTime.now().difference(leftAt!).inSeconds;
    leftAt = null;
    if (seconds < graceSeconds) return;

    bool hasPin = await lockService.hasPin();
    if (!mounted) return;
    if (hasPin) {
      setState(() {
        isLocked = true;
      });
    }
  }

  void _unlock() {
    setState(() {
      isLocked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> layers = [widget.child];

    if (isChecking) {
      layers.add(const Positioned.fill(child: ColoredBox(color: AppColors.paper)));
    } else if (isLocked) {
      layers.add(
        Positioned.fill(
          child: ColoredBox(
            color: AppColors.paper,
            child: PinScreen(mode: PinMode.unlock, onDone: _unlock),
          ),
        ),
      );
    }

    return Stack(children: layers);
  }
}