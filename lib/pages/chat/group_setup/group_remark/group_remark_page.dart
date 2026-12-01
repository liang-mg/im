import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';

/// 群备注编辑页（仅自己可见的本地备注）
///
/// 与微信一致：顶部标题「备注」+ 提示「群聊的备注仅自己可见」，
/// 一行头像 + 输入框，下方「群聊名称：xxx 填入」可一键填入群名，
/// 底部「确定」在内容有变化时才可点（清空也属于变化，可用于删除备注）。
class GroupRemarkPage extends StatefulWidget {
  const GroupRemarkPage({
    super.key,
    required this.groupName,
    this.faceURL,
    this.remark = '',
  });

  final String groupName;
  final String? faceURL;
  final String remark;

  @override
  State<GroupRemarkPage> createState() => _GroupRemarkPageState();
}

class _GroupRemarkPageState extends State<GroupRemarkPage> {
  late final TextEditingController _ctrl;
  late final FocusNode _focusNode;
  final _green = const Color(0xFF07C160);

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.remark);
    _focusNode = FocusNode();
    _ctrl.addListener(_onChanged);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onChanged);
    _ctrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  bool get _canConfirm => _ctrl.text.trim() != widget.remark;

  void _fillGroupName() {
    final name = widget.groupName;
    _ctrl.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
    _focusNode.requestFocus();
  }

  void _confirm() {
    if (!_canConfirm) return;
    Get.back(result: _ctrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Styles.c_FFFFFF,
      appBar: TitleBar.back(
        title: StrRes.remark,
        backgroundColor: Styles.c_FFFFFF,
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => _focusNode.unfocus(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            10.verticalSpace,
            StrRes.groupRemarkHint.toText
              ..style = TextStyle(fontSize: 14.sp, color: const Color(0xFF9AA0A6))
              ..textAlign = TextAlign.center,
            18.verticalSpace,
            _buildInputRow(),
            Container(
              height: .5,
              margin: EdgeInsets.only(left: 16.w),
              color: const Color(0xFFEDEFF2),
            ),
            _buildGroupNameRow(),
            const Spacer(),
            Center(child: _buildConfirmBtn()),
            40.verticalSpace,
          ],
        ),
      ),
    );
  }

  Widget _buildInputRow() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AvatarView(
            width: 44.w,
            height: 44.h,
            url: widget.faceURL,
            text: widget.groupName,
            textStyle: Styles.ts_FFFFFF_14sp,
            borderRadius: BorderRadius.circular(4.r),
          ),
          12.horizontalSpace,
          Expanded(
            child: TextField(
              controller: _ctrl,
              focusNode: _focusNode,
              autofocus: true,
              maxLines: 1,
              maxLength: 30,
              style: TextStyle(fontSize: 16.sp, color: Styles.c_0C1C33),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _confirm(),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                counterText: '',
                contentPadding: EdgeInsets.symmetric(vertical: 8.h),
                hintText: StrRes.remarkHint,
                hintStyle: TextStyle(
                  fontSize: 16.sp,
                  color: const Color(0xFFB8BDC6),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupNameRow() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${StrRes.groupNameLabel}${widget.groupName}  ',
              style: TextStyle(fontSize: 13.sp, color: const Color(0xFF9AA0A6)),
            ),
            TextSpan(
              text: StrRes.fillIn,
              style: TextStyle(fontSize: 13.sp, color: const Color(0xFF576B95)),
              recognizer: TapGestureRecognizer()..onTap = _fillGroupName,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmBtn() {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _canConfirm ? _confirm : null,
      child: Container(
        width: 220.w,
        height: 44.h,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _canConfirm ? _green : const Color(0xFFEDEFF2),
          borderRadius: BorderRadius.circular(6.r),
        ),
        child: StrRes.determine.toText
          ..style = TextStyle(
            fontSize: 16.sp,
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
      ),
    );
  }
}
