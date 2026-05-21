import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/bill.dart';
import '../../data/models/bill_type.dart';
import '../../data/models/category.dart';
import '../../data/models/subscription_status.dart';
import '../../services/asr_service.dart';
import '../../services/voice_recording_service.dart';
import '../screens/records/records_screen.dart';
import '../theme/color.dart';

enum VoiceDialogState {
  idle,
  listening,
  processing,
  result,
  error,
}

class MicrophoneFab extends ConsumerStatefulWidget {
  const MicrophoneFab({super.key});

  @override
  ConsumerState<MicrophoneFab> createState() => _MicrophoneFabState();
}

class _MicrophoneFabState extends ConsumerState<MicrophoneFab>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}

class VoiceRecordingDialog extends ConsumerStatefulWidget {
  const VoiceRecordingDialog({super.key});

  @override
  ConsumerState<VoiceRecordingDialog> createState() => _VoiceRecordingDialogState();
}

class _VoiceRecordingDialogState extends ConsumerState<VoiceRecordingDialog>
    with SingleTickerProviderStateMixin {
  final _recordingService = VoiceRecordingService();
  final _asrService = AsrService();

  VoiceDialogState _state = VoiceDialogState.idle;
  String? _recognizedText;
  String? _errorMessage;
  AsrResult? _asrResult;
  bool _isRecording = false;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  StreamSubscription? _recordingStateSub;
  StreamSubscription? _asrStateSub;
  StreamSubscription? _amplitudeSub;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.3).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _recordingStateSub = _recordingService.recordingStateStream.listen((state) {
      if (!mounted) return;
      switch (state) {
        case RecordingState.recording:
          setState(() {
            _state = VoiceDialogState.listening;
            _isRecording = true;
          });
          break;
        case RecordingState.processing:
          setState(() {
            _state = VoiceDialogState.processing;
            _isRecording = false;
          });
          break;
        case RecordingState.idle:
          break;
        case RecordingState.cancelled:
          Navigator.of(context).pop();
          break;
        case RecordingState.error:
          setState(() {
            _state = VoiceDialogState.error;
            _errorMessage = '录音失败';
          });
          break;
      }
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _recordingStateSub?.cancel();
    _asrStateSub?.cancel();
    _amplitudeSub?.cancel();
    _recordingService.close();
    _asrService.close();
    super.dispose();
  }

  Future<void> _startRecording() async {
    setState(() {
      _state = VoiceDialogState.listening;
      _isRecording = true;
      _recognizedText = null;
      _errorMessage = null;
      _asrResult = null;
    });
    _pulseController.repeat(reverse: true);

    _recordingService.setProcessing();

    await Future.delayed(const Duration(milliseconds: 500));
    final audioData = await _recordingService.startRecording();
    _recordingService.stopRecording();

    if (audioData == null || audioData.isEmpty) {
      if (mounted) {
        setState(() {
          _state = VoiceDialogState.error;
          _errorMessage = '录音失败，请检查麦克风权限';
        });
      }
      return;
    }

    if (!mounted) return;
    setState(() => _state = VoiceDialogState.processing);

    final wavBase64 = _recordingService.pcmToWavBase64(audioData);
    if (wavBase64 == null) {
      setState(() {
        _state = VoiceDialogState.error;
        _errorMessage = '音频处理失败';
      });
      return;
    }

    final wavBytes = Uint8List.fromList(
      _recordingService.pcmToWav(audioData),
    );

    _asrResult = await _asrService.recognize(wavBytes);

    if (!mounted) return;
    if (_asrResult!.error != null) {
      setState(() {
        _state = VoiceDialogState.error;
        _errorMessage = _asrResult!.error;
      });
    } else {
      setState(() {
        _state = VoiceDialogState.result;
        _recognizedText = _asrResult!.text;
      });
    }
  }

  void _cancelRecording() {
    _pulseController.stop();
    _recordingService.cancelRecording();
  }

  Future<void> _confirmAndSave() async {
    if (_asrResult == null) return;

    final amount = _asrResult!.billAmount ?? 0;
    final categoryId = _asrResult!.billCategoryId ?? 'other';
    final description = _asrResult!.billDescription ?? _recognizedText ?? '';
    final typeStr = _asrResult!.billType ?? 'EXPENSE';
    final type = typeStr.toUpperCase() == 'INCOME' || typeStr.toUpperCase() == 'ASSET'
        ? BillType.income
        : BillType.expense;
    final timestamp = _asrResult!.billTimestamp != null
        ? (_asrResult!.billTimestamp! * 1000)
        : DateTime.now().millisecondsSinceEpoch;

    try {
      final repo = await ref.read(billRepositoryProvider.future);
      final bill = Bill(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        amount: amount,
        description: description,
        categoryId: categoryId,
        type: type,
        timestamp: timestamp,
      );
      await repo.insertBill(bill);
      ref.invalidate(allBillsProvider);
      ref.invalidate(todayExpenseProvider);
      ref.invalidate(todayIncomeProvider);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已记录：${Category.findById(categoryId)?.name ?? '其他'} ¥${amount.toStringAsFixed(2)}'),
            backgroundColor: AppColors.primaryLight,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _getTitle(),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            _buildContent(),
            const SizedBox(height: 24),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  String _getTitle() {
    switch (_state) {
      case VoiceDialogState.idle:
        return '语音记账';
      case VoiceDialogState.listening:
        return '正在听...';
      case VoiceDialogState.processing:
        return '正在识别...';
      case VoiceDialogState.result:
        return '识别结果';
      case VoiceDialogState.error:
        return '出错了';
    }
  }

  Widget _buildContent() {
    switch (_state) {
      case VoiceDialogState.idle:
        return Column(
          children: [
            AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (ctx, child) => Transform.scale(
                scale: _pulseAnimation.value,
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryLight.withOpacity(0.4),
                        blurRadius: 20 * _pulseAnimation.value,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.mic, color: Colors.white, size: 40),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('按住说话', style: TextStyle(color: Colors.grey, fontSize: 14)),
          ],
        );

      case VoiceDialogState.listening:
        return Column(
          children: [
            AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (ctx, child) => Transform.scale(
                scale: _pulseAnimation.value,
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withOpacity(0.4),
                        blurRadius: 20 * _pulseAnimation.value,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.mic, color: Colors.white, size: 40),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('松开结束录音', style: TextStyle(color: Colors.grey, fontSize: 14)),
            const SizedBox(height: 8),
            const Text('「今天中午吃饭花了50元」', style: TextStyle(color: Colors.grey, fontSize: 13)),
          ],
        );

      case VoiceDialogState.processing:
        return Column(
          children: [
            SizedBox(
              width: 60,
              height: 60,
              child: CircularProgressIndicator(
                color: AppColors.primaryLight,
                strokeWidth: 3,
              ),
            ),
            const SizedBox(height: 16),
            const Text('正在识别语音内容...', style: TextStyle(color: Colors.grey, fontSize: 14)),
          ],
        );

      case VoiceDialogState.result:
        final cat = Category.findById(_asrResult?.billCategoryId ?? 'other');
        final isExpense = (_asrResult?.billType ?? 'EXPENSE').toUpperCase() != 'INCOME';
        return Column(
          children: [
            if (_recognizedText != null && _recognizedText!.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '「$_recognizedText」',
                  style: const TextStyle(fontSize: 16, height: 1.5),
                  textAlign: TextAlign.center,
                ),
              ),
            if (_asrResult?.billAmount != null && _asrResult!.billAmount! > 0) ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(cat?.emoji ?? '', style: const TextStyle(fontSize: 32)),
                  const SizedBox(width: 12),
                  Text(
                    '${isExpense ? '支出' : '收入'} ¥${_asrResult!.billAmount!.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: isExpense ? AppColors.expenseLight : AppColors.incomeLight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                cat?.name ?? '其他',
                style: const TextStyle(color: Colors.grey, fontSize: 14),
              ),
            ],
          ],
        );

      case VoiceDialogState.error:
        return Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.error_outline, color: Colors.red, size: 36),
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? '发生未知错误',
              style: const TextStyle(color: Colors.red, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        );
    }
  }

  Widget _buildActions() {
    switch (_state) {
      case VoiceDialogState.idle:
        return GestureDetector(
          onLongPressStart: (_) => _startRecording(),
          onLongPressEnd: (_) => _cancelRecording(),
          child: FilledButton.icon(
            onPressed: () {
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (_) => _VoiceRecordingDialog(),
              );
            },
            icon: const Icon(Icons.mic),
            label: const Text('按住说话'),
          ),
        );

      case VoiceDialogState.listening:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: _cancelRecording,
              child: const Text('取消'),
            ),
          ],
        );

      case VoiceDialogState.processing:
        return const SizedBox(height: 48);

      case VoiceDialogState.result:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('取消'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _confirmAndSave,
                child: const Text('确认添加'),
              ),
            ),
          ],
        );

      case VoiceDialogState.error:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('关闭'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  setState(() => _state = VoiceDialogState.idle);
                },
                child: const Text('重试'),
              ),
            ),
          ],
        );
    }
  }
}

class MicrophoneFabButton extends StatelessWidget {
  const MicrophoneFabButton({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: (_) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const VoiceRecordingDialog(),
        );
      },
      child: FloatingActionButton.large(
        onPressed: () {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (_) => const VoiceRecordingDialog(),
          );
        },
        backgroundColor: AppColors.primaryLight,
        child: const Icon(Icons.mic, color: Colors.white, size: 36),
      ),
    );
  }
}
