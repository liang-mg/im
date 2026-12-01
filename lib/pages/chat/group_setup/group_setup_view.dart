import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';

import 'group_setup_logic.dart';

class GroupSetupPage extends StatelessWidget {
  final logic = Get.find<GroupSetupLogic>();

  GroupSetupPage({super.key});

  static const _green = Color(0xFF07C160);

  @override
  Widget build(BuildContext context) => Obx(_buildPage);

  Widget _buildPage() {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F6),
      appBar: TitleBar.back(
        title: '${StrRes.chatInfo}(${logic.displayMemberCount})',
        right: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: logic.searchMember,
          child: Padding(
            padding: EdgeInsets.only(left: 8.w),
            child: Icon(
              Icons.search,
              size: 24.w,
              color: Styles.c_0C1C33,
            ),
          ),
        ),
      ),
      body: Obx(
        () => ListView(
          padding: EdgeInsets.only(bottom: 40.h),
          children: [
            _buildMemberView(),
            if (logic.isJoinedGroup.value) ...[
              8.verticalSpace,
              _buildBlock([
                _cell(
                  StrRes.groupName,
                  value: logic.groupInfo.value.groupName,
                  onTap: logic.isOwnerOrAdmin ? logic.modifyGroupNamePress : null,
                ),
                _cell(
                  StrRes.groupQrcode,
                  onTap: logic.viewGroupQrcode,
                ),
                _cell(
                  StrRes.groupAnnouncement,
                  value: (logic.groupInfo.value.notification ?? '').isEmpty
                      ? StrRes.notSet
                      : logic.groupInfo.value.notification,
                  maxValueWidth: 190.w,
                  onTap: logic.viewAnnouncement,
                ),
                _cell(
                  StrRes.remark,
                  value: logic.groupRemark.value.isEmpty ? null : logic.groupRemark.value,
                  onTap: logic.modifyRemark,
                ),
              ]),
              8.verticalSpace,
              _buildBlock([
                _cell(StrRes.quicklyFindChatHistory, onTap: logic.findChatContent),
              ]),
              8.verticalSpace,
              _buildBlock([
                _switchCell(
                  StrRes.messageNotDisturb,
                  logic.conversationInfo.value.recvMsgOpt != 0,
                  logic.switchNotDisturb,
                ),
                _switchCell(
                  StrRes.topChat,
                  logic.conversationInfo.value.isPinned == true,
                  logic.switchPinned,
                ),
                _switchCell(
                  StrRes.saveToContacts,
                  logic.isSavedToContacts.value,
                  logic.switchSaveToContacts,
                ),
              ]),
              8.verticalSpace,
              _buildBlock([
                _cell(
                  StrRes.myGroupMemberNickname,
                  value: logic.myGroupMembersInfo.value.nickname,
                  onTap: logic.modifyMyNickname,
                ),
                _switchCell(
                  StrRes.showMemberNickname,
                  logic.showMemberNickname.value,
                  logic.switchShowMemberNickname,
                ),
              ]),
            ],
            8.verticalSpace,
            if (logic.isOwner)
              _buildBlock([
                _cell(StrRes.groupManage, onTap: logic.groupManage),
              ]),
            8.verticalSpace,
            _buildBlock([
              _cell(
                logic.isJoinedGroup.value ? StrRes.exitGroup : StrRes.delete,
                isDanger: true,
                onTap: logic.quitGroup,
              ),
            ]),
          ],
        ),
      ),
    );
  }

  // ---------------- 成员宫格 ----------------

  Widget _buildMemberView() {
    final list = logic.memberList;
    final showCount = math.min(list.length, 8);
    final tiles = <Widget>[];
    for (var i = 0; i < showCount; i++) {
      tiles.add(_memberTile(list[i]));
    }
    tiles.add(_addTile());
    if (logic.isOwnerOrAdmin && list.length > 8) {
      tiles.add(_delTile());
    }

    return Container(
      color: Styles.c_FFFFFF,
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 12.h),
      child: Column(
        children: [
          GridView.count(
            crossAxisCount: 5,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8.h,
            crossAxisSpacing: 0,
            childAspectRatio: 62.w / 84.h,
            children: tiles,
          ),
          Container(
            height: .5,
            margin: EdgeInsets.only(top: 8.h),
            color: const Color(0xFFEDEFF2),
          ),
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: logic.viewGroupMembers,
            child: Container(
              height: 48.h,
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  '${StrRes.viewAllGroupMembers.replaceFirst('%s', '${logic.displayMemberCount}')}'
                      .toText
                    ..style = Styles.ts_8E9AB0_14sp,
                  2.horizontalSpace,
                  Icon(
                    Icons.chevron_right,
                    size: 18.w,
                    color: Styles.c_8E9AB0,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberTile(GroupMembersInfo info) {
    final isOwner = logic.groupInfo.value.ownerUserID == info.userID;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => logic.viewMemberInfo(info),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              AvatarView(
                width: 46.w,
                height: 46.h,
                url: info.faceURL,
                text: info.nickname,
                textStyle: Styles.ts_FFFFFF_14sp,
                borderRadius: BorderRadius.circular(6.r),
              ),
              if (isOwner)
                Positioned(
                  bottom: 0,
                  left: 0,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 3.w),
                    decoration: BoxDecoration(
                      color: _green,
                      borderRadius: BorderRadius.only(
                        topRight: Radius.circular(4.r),
                        bottomLeft: Radius.circular(6.r),
                      ),
                    ),
                    child: StrRes.groupOwner.toText
                      ..style = const TextStyle(
                        fontSize: 8,
                        color: Colors.white,
                      ),
                  ),
                ),
            ],
          ),
          6.verticalSpace,
          SizedBox(
            width: 56.w,
            child: (info.nickname ?? '').toText
              ..style = const TextStyle(fontSize: 10, color: Color(0xFF9AA0A6))
              ..maxLines = 1
              ..overflow = TextOverflow.ellipsis
              ..textAlign = TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _addTile() {
    return GestureDetector(
      onTap: logic.addMember,
      behavior: HitTestBehavior.translucent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46.w,
            height: 46.h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6.r),
              border: Border.all(color: const Color(0xFFD8DBE0), width: .8),
            ),
            child: Icon(
              Icons.add,
              size: 22.w,
              color: const Color(0xFFB5BAC2),
            ),
          ),
          6.verticalSpace,
          6.verticalSpace,
        ],
      ),
    );
  }

  Widget _delTile() {
    return GestureDetector(
      onTap: logic.removeMember,
      behavior: HitTestBehavior.translucent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46.w,
            height: 46.h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6.r),
              border: Border.all(color: const Color(0xFFFFD9D6), width: .8),
            ),
            child: Icon(
              Icons.remove,
              size: 22.w,
              color: const Color(0xFFFF7A70),
            ),
          ),
          6.verticalSpace,
          6.verticalSpace,
        ],
      ),
    );
  }

  // ---------------- 列表项 ----------------

  Widget _buildBlock(List<Widget> children) {
    final list = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        list.add(Container(
          height: .5,
          margin: EdgeInsets.only(left: 16.w),
          color: const Color(0xFFEDEFF2),
        ));
      }
      list.add(children[i]);
    }
    return Container(
      color: Styles.c_FFFFFF,
      child: Column(children: list),
    );
  }

  Widget _cell(
    String text, {
    String? value,
    double? maxValueWidth,
    bool isDanger = false,
    bool showArrow = true,
    Function()? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.translucent,
      child: Container(
        constraints: BoxConstraints(minHeight: 50.h),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        child: Row(
          children: [
            Expanded(
              child: text.toText
                ..style = isDanger
                    ? Styles.ts_FF381F_17sp
                    : Styles.ts_0C1C33_17sp
                ..maxLines = 1,
            ),
            if (null != value)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxValueWidth ?? 200.w),
                child: value.toText
                  ..style = Styles.ts_8E9AB0_14sp
                  ..maxLines = 1
                  ..overflow = TextOverflow.ellipsis
                  ..textAlign = TextAlign.right,
              ),
            if (showArrow)
              Padding(
                padding: EdgeInsets.only(left: 4.w),
                child: Icon(
                  Icons.chevron_right,
                  size: 18.w,
                  color: const Color(0xFFC8CDD4),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _switchCell(String text, bool on, ValueChanged<bool> onChanged) {
    return Container(
      constraints: BoxConstraints(minHeight: 50.h),
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      child: Row(
        children: [
          Expanded(
            child: text.toText
              ..style = Styles.ts_0C1C33_17sp
              ..maxLines = 1,
          ),
          Transform.scale(
            scale: .8,
            child: CupertinoSwitch(
              value: on,
              activeColor: _green,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
