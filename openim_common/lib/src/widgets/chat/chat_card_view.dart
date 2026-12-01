import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:openim_common/openim_common.dart';

/// 个人名片消息卡片
class ChatCardView extends StatelessWidget {
  const ChatCardView({
    Key? key,
    required this.isISend,
    required this.message,
    this.onTap,
  }) : super(key: key);

  final bool isISend;
  final Message message;
  final Function()? onTap;

  String get _nickname => message.cardElem?.nickname ?? '';

  String? get _faceURL => message.cardElem?.faceURL;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: onTap,
      child: SizedBox(
        width: 200.w,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AvatarView(
              width: 42.w,
              height: 42.h,
              url: _faceURL,
              text: _nickname,
              borderRadius: BorderRadius.circular(4.r),
            ),
            10.horizontalSpace,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _nickname.toText
                    ..style = Styles.ts_0C1C33_14sp
                    ..maxLines = 1
                    ..overflow = TextOverflow.ellipsis,
                  4.verticalSpace,
                  Container(width: 120.w, height: 0.5.h, color: Styles.c_F0F2F6),
                  4.verticalSpace,
                  StrRes.carte.toText..style = Styles.ts_8E9AB0_12sp,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
