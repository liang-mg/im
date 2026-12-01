import 'package:emoji_picker_flutter/emoji_picker_flutter.dart' as epf;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:openim_common/openim_common.dart';

/// 表情面板（Unicode emoji，选中后自动插入输入框）
class ChatEmojiPanel extends StatelessWidget {
  const ChatEmojiPanel({
    Key? key,
    this.controller,
  }) : super(key: key);

  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    final panelHeight = 240.h;
    return Container(
      height: panelHeight,
      color: Styles.c_F0F2F6,
      child: epf.EmojiPicker(
        textEditingController: controller,
        config: epf.Config(
          height: panelHeight,
          locale: const Locale('zh'),
          checkPlatformCompatibility: true,
        ),
      ),
    );
  }
}
