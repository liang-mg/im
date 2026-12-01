import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:openim_common/openim_common.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

/// 输入框左侧「按住 说话」录音条
class VoiceRecordBar extends StatefulWidget {
  const VoiceRecordBar({
    Key? key,
    required this.onCompleted,
  }) : super(key: key);

  /// 录音结束回调：文件路径 + 时长（秒）
  final void Function(String path, int seconds) onCompleted;

  @override
  State<VoiceRecordBar> createState() => _VoiceRecordBarState();
}

class _VoiceRecordBarState extends State<VoiceRecordBar> {
  final AudioRecorder _recorder = AudioRecorder();
  Timer? _timer;
  int _seconds = 0;
  bool _recording = false;
  bool _cancel = false;
  String? _path;

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_recording) return;
    try {
      final status = await Permission.microphone.request();
      if (!status.isGranted) {
        IMViews.showToast(StrRes.microphone);
        return;
      }
      if (!await _recorder.hasPermission()) {
        IMViews.showToast(StrRes.microphone);
        return;
      }
      final dir = await getTemporaryDirectory();
      _path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: _path!,
      );
      if (!mounted) return;
      setState(() {
        _recording = true;
        _cancel = false;
        _seconds = 0;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _seconds++);
      });
    } catch (e) {
      Logger.print('start record failed: $e');
      IMViews.showToast('$e');
    }
  }

  Future<void> _stop() async {
    if (!_recording) return;
    _timer?.cancel();
    String? path;
    try {
      path = await _recorder.stop();
    } catch (e) {
      Logger.print('stop record failed: $e');
    }
    final seconds = _seconds;
    final cancelled = _cancel;
    if (mounted) {
      setState(() {
        _recording = false;
        _cancel = false;
      });
    }
    final filePath = path ?? _path;
    if (filePath == null) return;
    if (cancelled) {
      _delete(filePath);
      return;
    }
    if (seconds < 1) {
      _delete(filePath);
      IMViews.showToast(StrRes.voiceTooShort);
      return;
    }
    widget.onCompleted(filePath, seconds);
  }

  void _delete(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  void _onMove(LongPressMoveUpdateDetails details) {
    if (!_recording) return;
    final cancel = details.offsetFromOrigin.dy < -60.h;
    if (cancel != _cancel) setState(() => _cancel = cancel);
  }

  @override
  Widget build(BuildContext context) {
    final hint = !_recording
        ? StrRes.holdTalk
        : _cancel
            ? StrRes.liftFingerToCancelSend
            : '${StrRes.releaseToSend} ${_formatSeconds(_seconds)}';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (_) => _start(),
      onLongPressMoveUpdate: _onMove,
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: Container(
        margin: EdgeInsets.only(top: 10.h, bottom: 10.h),
        height: 36.h,
        decoration: BoxDecoration(
          color: _recording ? (_cancel ? Styles.c_FF381F : Styles.c_0089FF) : Styles.c_FFFFFF,
          borderRadius: BorderRadius.circular(4.r),
        ),
        alignment: Alignment.center,
        child: hint.toText
          ..style = (_recording ? Styles.ts_FFFFFF_17sp : Styles.ts_0C1C33_17sp)
          ..textAlign = TextAlign.center,
      ),
    );
  }

  String _formatSeconds(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
