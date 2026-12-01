import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';

import '../../../../routes/app_navigator.dart';
import '../group_member_list/group_member_list_logic.dart';

/// 群成员搜索页
///
/// 打开时一次性把群成员拉到本地（分页拉取），之后随输入实时过滤，
/// 匹配「群昵称」和「用户 ID」，点击进入资料页。
class SearchGroupMemberLogic extends GetxController {
  final searchCtrl = TextEditingController();
  final focusNode = FocusNode();

  final allMembers = <GroupMembersInfo>[].obs;
  final resultList = <GroupMembersInfo>[].obs;
  final keyword = ''.obs;
  final isLoading = false.obs;

  late GroupInfo groupInfo;
  late GroupMemberOpType opType;

  static const _pageSize = 100;
  static const _maxCount = 2000;

  @override
  void onInit() {
    final args = Get.arguments;
    groupInfo = args != null && args['groupInfo'] is GroupInfo
        ? args['groupInfo']
        : GroupInfo(groupID: '', groupName: '');
    opType = args != null && args['opType'] is GroupMemberOpType
        ? args['opType']
        : GroupMemberOpType.view;
    searchCtrl.addListener(_onKeywordChanged);
    super.onInit();
  }

  @override
  void onReady() {
    _loadAllMembers();
    super.onReady();
  }

  @override
  void onClose() {
    searchCtrl.removeListener(_onKeywordChanged);
    searchCtrl.dispose();
    focusNode.dispose();
    super.onClose();
  }

  bool get isTransferMode => opType == GroupMemberOpType.transferRight;

  bool get isMultiSelMode =>
      opType == GroupMemberOpType.at ||
      opType == GroupMemberOpType.del ||
      opType == GroupMemberOpType.call;

  Future<void> _loadAllMembers() async {
    if (groupInfo.groupID.isEmpty) return;
    isLoading.value = true;
    final list = <GroupMembersInfo>[];
    try {
      var offset = 0;
      while (true) {
        final page = await OpenIM.iMManager.groupManager.getGroupMemberList(
          groupID: groupInfo.groupID,
          count: _pageSize,
          offset: offset,
        );
        list.addAll(page);
        if (page.length < _pageSize || list.length >= _maxCount) break;
        offset = list.length;
      }
    } catch (e) {
      Logger.print('load group members for search failed: $e');
    }
    allMembers.assignAll(list);
    _filter();
    isLoading.value = false;
  }

  void _onKeywordChanged() {
    keyword.value = searchCtrl.text.trim();
    _filter();
  }

  void _filter() {
    final kw = keyword.value.toLowerCase();
    if (kw.isEmpty) {
      resultList.assignAll(allMembers);
      return;
    }
    resultList.assignAll(
      allMembers.where((e) {
        final nickname = (e.nickname ?? '').toLowerCase();
        final userID = (e.userID ?? '').toLowerCase();
        return nickname.contains(kw) || userID.contains(kw);
      }).toList(),
    );
  }

  void clearKeyword() {
    searchCtrl.clear();
    focusNode.requestFocus();
  }

  void click(GroupMembersInfo info) {
    // 转让群主 / @成员 / 移出成员 / 选人通话：把结果回传给上个页面
    if (isTransferMode || isMultiSelMode) {
      Get.back(result: info);
      return;
    }
    AppNavigator.startUserProfilePane(
      userID: info.userID!,
      groupID: info.groupID ?? groupInfo.groupID,
      nickname: info.nickname,
      faceURL: info.faceURL,
    );
  }
}
