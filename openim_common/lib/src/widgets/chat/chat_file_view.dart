import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:openim_common/openim_common.dart';

/// 文件消息卡片
class ChatFileView extends StatelessWidget {
  const ChatFileView({
    Key? key,
    required this.isISend,
    required this.message,
  }) : super(key: key);

  final bool isISend;
  final Message message;

  String get _fileName => message.fileElem?.fileName ?? '';

  String get _fileSize {
    final size = message.fileElem?.fileSize ?? 0;
    return size <= 0 ? '' : IMUtils.formatBytes(size);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220.w,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IMUtils.fileIcon(_fileName).toImage
            ..width = 40.w
            ..height = 40.h,
          8.horizontalSpace,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _fileName.toText
                  ..style = Styles.ts_0C1C33_14sp
                  ..maxLines = 2
                  ..overflow = TextOverflow.ellipsis,
                if (_fileSize.isNotEmpty) ...[
                  2.verticalSpace,
                  _fileSize.toText..style = Styles.ts_8E9AB0_12sp,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
