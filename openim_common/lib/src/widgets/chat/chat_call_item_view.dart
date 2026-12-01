import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:openim_common/openim_common.dart';

class ChatCallItemView extends StatelessWidget {
  const ChatCallItemView({
    Key? key,
    required this.type,
    required this.content,
    this.isISend = false,
  }) : super(key: key);

  final String content;
  final String type;
  /// 是否自己发出：图标放在靠近头像的一侧（自己=文字右边，对方=文字左边）
  final bool isISend;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      content,
      style: Styles.ts_0C1C33_17sp,
    );

    if (type == 'audio') {
      // 语音：使用手绘听筒图标
      final icon = ImageRes.voiceCallHand.toImage
        ..width = 22.w
        ..height = 22.h;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isISend) ...[
            icon,
            8.horizontalSpace,
          ],
          text,
          if (isISend) ...[
            8.horizontalSpace,
            icon,
          ],
        ],
      );
    }

    // 视频：保持原图标、原位（文字左边）
    final icon = ImageRes.videoCallMsg.toImage
      ..width = 18.w
      ..height = 18.h
      ..color = Styles.c_0C1C33;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isISend) ...[
          icon,
          8.horizontalSpace,
        ],
        text,
        if (isISend) ...[
          8.horizontalSpace,
          icon,
        ],
      ],
    );
  }
}
