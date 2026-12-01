import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';
import 'package:search_keyword_text/search_keyword_text.dart';

import 'search_group_member_logic.dart';

class SearchGroupMemberPage extends StatelessWidget {
  final logic = Get.find<SearchGroupMemberLogic>();

  SearchGroupMemberPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Styles.c_FFFFFF,
      body: Column(
        children: [
          _buildAppBar(context),
          Expanded(
            child: Obx(() {
              if (logic.isLoading.value) {
                return const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              if (logic.resultList.isEmpty) return _buildEmptyView();
              return ListView.builder(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: logic.resultList.length,
                itemBuilder: (_, index) => _buildItemView(logic.resultList[index]),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    final paddingTop = MediaQuery.of(context).padding.top;
    return Container(
      color: Styles.c_FFFFFF,
      padding: EdgeInsets.only(top: paddingTop),
      child: SizedBox(
        height: 52.h,
        child: Row(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => Get.back(),
              child: Container(
                width: 44.w,
                height: 52.h,
                alignment: Alignment.center,
                child: Icon(
                  Icons.arrow_back_ios_new,
                  size: 18.w,
                  color: Styles.c_0C1C33,
                ),
              ),
            ),
            Expanded(
              child: SearchBox(
                controller: logic.searchCtrl,
                focusNode: logic.focusNode,
                enabled: true,
                autofocus: true,
                height: 34.h,
                hintText: StrRes.searchGroupMember,
                textStyle: TextStyle(fontSize: 15.sp, color: Styles.c_0C1C33),
                hintStyle: Styles.ts_8E9AB0_15sp,
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => Get.back(),
              child: Container(
                height: 52.h,
                padding: EdgeInsets.symmetric(horizontal: 12.w),
                alignment: Alignment.center,
                child: StrRes.cancel.toText
                  ..style = TextStyle(fontSize: 15.sp, color: Styles.c_0C1C33),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemView(GroupMembersInfo info) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => logic.click(info),
      child: Container(
        height: 64.h,
        color: Styles.c_FFFFFF,
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        child: Row(
          children: [
            AvatarView(
              url: info.faceURL,
              text: info.nickname,
            ),
            10.horizontalSpace,
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: SearchKeywordText(
                      text: info.nickname ?? '',
                      keyText: logic.keyword.value,
                      style: Styles.ts_0C1C33_17sp,
                      keyStyle: Styles.ts_0089FF_17sp,
                      maxLines: 1,
                    ),
                  ),
                  if (info.roleLevel == GroupRoleLevel.owner)
                    Padding(
                      padding: EdgeInsets.only(left: 6.w),
                      child: StrRes.groupOwner.toText..style = Styles.ts_8E9AB0_14sp,
                    ),
                  if (info.roleLevel == GroupRoleLevel.admin)
                    Padding(
                      padding: EdgeInsets.only(left: 6.w),
                      child: StrRes.groupAdmin.toText..style = Styles.ts_8E9AB0_14sp,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyView() {
    return Container(
      padding: EdgeInsets.only(top: 80.h),
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off,
            size: 56.w,
            color: const Color(0xFFC8CDD4),
          ),
          10.verticalSpace,
          StrRes.noSearchMemberResult.toText..style = Styles.ts_8E9AB0_15sp,
        ],
      ),
    );
  }
}
