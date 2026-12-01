import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';

/// 群公告：所有人可查看，群主/管理员可编辑
class GroupAnnouncementPage extends StatefulWidget {
  const GroupAnnouncementPage({
    super.key,
    required this.groupID,
    this.notification,
    this.canEdit = false,
  });

  final String groupID;
  final String? notification;
  final bool canEdit;

  @override
  State<GroupAnnouncementPage> createState() => _GroupAnnouncementPageState();
}

class _GroupAnnouncementPageState extends State<GroupAnnouncementPage> {
  late final TextEditingController _ctrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.notification ?? '');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      IMViews.showToast('请输入群公告内容');
      return;
    }
    _saving = true;
    try {
      await OpenIM.iMManager.groupManager.setGroupInfo(
        GroupInfo(
          groupID: widget.groupID,
          notification: text,
        ),
      );
      Get.back(result: text);
    } catch (e) {
      IMViews.showToast(e.toString());
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = _ctrl.text.trim();
    return Scaffold(
      backgroundColor: Styles.c_F8F9FA,
      appBar: TitleBar.back(
        title: StrRes.groupAnnouncement,
        right: widget.canEdit
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _save,
                child: Padding(
                  padding: EdgeInsets.only(left: 8.w),
                  child: '完成'.toText..style = Styles.ts_0089FF_14sp,
                ),
              )
            : null,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: widget.canEdit
            ? Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Styles.c_FFFFFF,
                  borderRadius: BorderRadius.circular(6.r),
                ),
                child: TextField(
                  controller: _ctrl,
                  autofocus: (widget.notification ?? '').isEmpty,
                  maxLines: null,
                  minLines: 6,
                  maxLength: 500,
                  inputFormatters: [LengthLimitingTextInputFormatter(500)],
                  style: TextStyle(fontSize: 15.sp, color: Styles.c_0C1C33),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: '请输入群公告，群成员都能看到',
                    hintStyle: TextStyle(fontSize: 15, color: Color(0xFF9AA0A6)),
                  ),
                ),
              )
            : Container(
                width: double.infinity,
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Styles.c_FFFFFF,
                  borderRadius: BorderRadius.circular(6.r),
                ),
                child: (text.isEmpty ? StrRes.notSet : text).toText
                  ..style = TextStyle(fontSize: 15.sp, color: Styles.c_0C1C33)
                  ..maxLines = 100,
              ),
      ),
    );
  }
}
