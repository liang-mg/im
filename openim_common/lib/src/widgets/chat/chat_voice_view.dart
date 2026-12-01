import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:just_audio/just_audio.dart';
import 'package:openim_common/openim_common.dart';

/// 语音消息气泡：点击播放 / 停止，宽度随时长变化
class ChatVoiceView extends StatefulWidget {
  const ChatVoiceView({
    Key? key,
    required this.isISend,
    required this.message,
  }) : super(key: key);

  final bool isISend;
  final Message message;

  @override
  State<ChatVoiceView> createState() => _ChatVoiceViewState();
}

class _ChatVoiceViewState extends State<ChatVoiceView> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  int get _duration => widget.message.soundElem?.duration ?? 0;

  double get _width {
    final d = _duration.clamp(1, 30);
    return (60 + d * 3.4).w;
  }

  @override
  void initState() {
    super.initState();
    _player.playerStateStream.listen((state) {
      if (!mounted) return;
      final playing = state.playing && state.processingState != ProcessingState.completed;
      if (playing != _playing) setState(() => _playing = playing);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.stop();
      return;
    }
    final path = widget.message.soundElem?.soundPath;
    final url = widget.message.soundElem?.sourceUrl;
    try {
      if (IMUtils.isNotNullEmptyStr(path) && File(path!).existsSync()) {
        await _player.setFilePath(path);
      } else if (IMUtils.isNotNullEmptyStr(url)) {
        await _player.setUrl(url!);
      } else {
        return;
      }
      await _player.play();
    } catch (e) {
      Logger.print('play voice failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final iconView = _playing
        ? (ImageRes.voiceBlackAnim.toLottie
          ..width = 20.w
          ..height = 20.h)
        : (ImageRes.voiceBlack.toImage
          ..width = 20.w
          ..height = 20.h);
    final durationView = '$_duration"'.toText..style = Styles.ts_0C1C33_17sp;

    final children = widget.isISend
        ? <Widget>[durationView, 6.horizontalSpace, iconView]
        : <Widget>[iconView, 6.horizontalSpace, durationView];

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _toggle,
      child: Container(
        height: 24.h,
        width: _width,
        alignment: widget.isISend ? Alignment.centerRight : Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }
}
