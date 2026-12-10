import 'package:flutter/material.dart';
import '../services/lock_service.dart';
import '../theme/app_theme.dart';
import 'pin_screen.dart';

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  LockService lockService = LockService();
  bool hasPin = false;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    bool value = await lockService.hasPin();
    if (!mounted) return;
    setState(() {
      hasPin = value;
      isLoading = false;
    });
  }

  Widget _buildCreateScreen(BuildContext context) {
    return const PinScreen(mode: PinMode.create);
  }

  Future<void> _createPin() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: _buildCreateScreen),
    );
    _refresh();
  }

  Future<void> _removePin() async {
    await lockService.removePin();
    _refresh();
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
        title: Text('Lock', style: AppTheme.heading(size: 22)),
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.leather),
            )
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    hasPin ? Icons.lock : Icons.lock_open,
                    size: 64,
                    color: AppColors.leather,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    hasPin
                        ? 'Your diary is locked with a PIN'
                        : 'Your diary is not locked',
                    style: AppTheme.handwriting(size: 20),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _createPin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.leather,
                        foregroundColor: AppColors.paper,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        hasPin ? 'Change PIN' : 'Set a PIN',
                        style: AppTheme.heading(size: 16, color: AppColors.paper),
                      ),
                    ),
                  ),
                  if (hasPin)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: _removePin,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.red,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text(
                            'Remove PIN',
                            style: AppTheme.heading(size: 16, color: AppColors.red),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}