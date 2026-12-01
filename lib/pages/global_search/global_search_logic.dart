import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';
import 'package:pull_to_refresh_new/pull_to_refresh.dart';

import '../conversation/conversation_logic.dart';

class GlobalSearchLogic extends CommonSearchLogic {
  final conversationLogic = Get.find<ConversationLogic>();
  final textMessageRefreshCtrl = RefreshController();
  final fileMessageRefreshCtrl = RefreshController();
  final contactsList = <dynamic>[].obs;
  final groupList = <GroupInfo>[].obs;
  final textSearchResultItems = <SearchResultItems>[].obs;

  final fileMessageList = <Message>[].obs;
  final index = 0.obs;
  final tabs = [
    StrRes.globalSearchAll,
    StrRes.globalSearchContacts,
    StrRes.globalSearchGroup,
    StrRes.globalSearchChatHistory,
    StrRes.globalSearchChatFile,
  ];

  int textMessagePageIndex = 1;
  int fileMessagePageIndex = 1;
  int count = 20;

  /// 是否有搜索关键字
  bool get hasKey => searchKey.isNotEmpty;

  switchTab(int index) {
    if (index != this.index.value) {
      this.index.value = index;
      if (hasKey) search(searchKey);
    }
  }

  /// 统一搜索入口：输入变化时调用，填充各结果列表
  Future<void> search(String key) async {
    clearList();
    if (!hasKey) return;

    switch (index.value) {
      case 1: // 联系人
        contactsList
          ..clear()
          ..addAll(await searchFriend());
        break;
      case 2: // 群组
        groupList
          ..clear()
          ..addAll(await searchGroup());
        break;
      case 3: // 聊天记录
        await searchTextMessages(reset: true);
        break;
      case 4: // 文件
        await searchFiles(reset: true);
        break;
      default: // 综合：联系人 + 群组 + 聊天记录
        contactsList
          ..clear()
          ..addAll(await searchFriend());
        groupList
          ..clear()
          ..addAll(await searchGroup());
        await searchTextMessages(reset: true);
        break;
    }
  }

  /// 搜索文本/@消息（分页）
  Future<void> searchTextMessages({bool reset = false}) async {
    if (reset) textMessagePageIndex = 1;
    final result = await searchTextMessage(
      pageIndex: textMessagePageIndex,
      count: count,
    );
    final items = result.searchResultItems ?? [];
    if (reset) {
      textSearchResultItems
        ..clear()
        ..addAll(items);
    } else {
      textSearchResultItems.addAll(items);
    }
    textMessagePageIndex++;
  }

  /// 搜索文件消息（分页）
  Future<void> searchFiles({bool reset = false}) async {
    if (reset) fileMessagePageIndex = 1;
    final result = await searchFileMessage(
      pageIndex: fileMessagePageIndex,
      count: count,
    );
    final items = result.searchResultItems ?? [];
    if (reset) {
      fileMessageList
        ..clear()
        ..addAll(items.map((e) => e.messageList ?? []).expand((e) => e));
    } else {
      fileMessageList.addAll(items.map((e) => e.messageList ?? []).expand((e) => e));
    }
    fileMessagePageIndex++;
  }

  @override
  void clearList() {
    contactsList.clear();
    groupList.clear();
    textSearchResultItems.clear();
    fileMessageList.clear();
  }
}

abstract class CommonSearchLogic extends GetxController {
  final searchCtrl = TextEditingController();
  final focusNode = FocusNode();

  void clearList();

  @override
  void onInit() {
    searchCtrl.addListener(_clearInput);
    super.onInit();
  }

  @override
  void onClose() {
    focusNode.dispose();
    searchCtrl.dispose();
    super.onClose();
  }

  _clearInput() {
    if (searchKey.isEmpty) {
      clearList();
    }
  }

  String get searchKey => searchCtrl.text.trim();

  Future<List<FriendInfo>> searchFriend() => Apis.searchFriendInfo(searchCtrl.text.trim())
      .then((list) => list.map((e) => FriendInfo.fromJson(e.toJson())).toList());

  Future<List<GroupInfo>> searchGroup() => OpenIM.iMManager.groupManager
      .searchGroups(keywordList: [searchCtrl.text.trim()], isSearchGroupName: true, isSearchGroupID: true);

  Future<SearchResult> searchTextMessage({
    int pageIndex = 1,
    int count = 20,
  }) =>
      OpenIM.iMManager.messageManager.searchLocalMessages(
        keywordList: [searchKey],
        messageTypeList: [MessageType.text, MessageType.atText],
        pageIndex: pageIndex,
        count: count,
      );

  Future<SearchResult> searchFileMessage({
    int pageIndex = 1,
    int count = 20,
  }) =>
      OpenIM.iMManager.messageManager.searchLocalMessages(
        keywordList: [searchKey],
        messageTypeList: [MessageType.file],
        pageIndex: pageIndex,
        count: count,
      );

  String? parseID(e) {
    if (e is ConversationInfo) {
      return e.isSingleChat ? e.userID : e.groupID;
    } else if (e is GroupInfo) {
      return e.groupID;
    } else if (e is UserInfo) {
      return e.userID;
    } else if (e is FriendInfo) {
      return e.userID;
    } else {
      return null;
    }
  }

  String? parseNickname(e) {
    if (e is ConversationInfo) {
      return e.showName;
    } else if (e is GroupInfo) {
      return e.groupName;
    } else if (e is UserInfo) {
      return e.nickname;
    } else if (e is FriendInfo) {
      return e.nickname;
    } else {
      return null;
    }
  }

  String? parseFaceURL(e) {
    if (e is ConversationInfo) {
      return e.faceURL;
    } else if (e is GroupInfo) {
      return e.faceURL;
    } else if (e is UserInfo) {
      return e.faceURL;
    } else if (e is FriendInfo) {
      return e.faceURL;
    } else {
      return null;
    }
  }
}
