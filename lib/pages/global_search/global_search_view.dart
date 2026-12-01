import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';
import 'package:search_keyword_text/search_keyword_text.dart';

import 'global_search_logic.dart';

class GlobalSearchPage extends StatelessWidget {
  final logic = Get.find<GlobalSearchLogic>();

  GlobalSearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    return TouchCloseSoftKeyboard(
      child: Scaffold(
        backgroundColor: Styles.c_F8F9FA,
        appBar: TitleBar.search(
          controller: logic.searchCtrl,
          focusNode: logic.focusNode,
          onChanged: (value) => logic.search(value),
          onCleared: () => logic.focusNode.requestFocus(),
        ),
        body: Column(
          children: [
            Obx(() => CustomTabBar(
                  index: logic.index.value,
                  labels: logic.tabs,
                  showUnderline: true,
                  onTabChanged: (i) => logic.switchTab(i),
                )),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    return Obx(() {
      if (!logic.hasKey) return const SizedBox();
      return IndexedStack(
        index: logic.index.value,
        children: [
          _allTab(),
          _contactsTab(),
          _groupTab(),
          _chatHistoryTab(),
          _fileTab(),
        ],
      );
    });
  }

  /// 综合：联系人 + 群组 + 聊天记录
  Widget _allTab() {
    return Obx(() {
      final hasResult = logic.contactsList.isNotEmpty ||
          logic.groupList.isNotEmpty ||
          logic.textSearchResultItems.isNotEmpty;
      if (!hasResult) return _emptyView;
      return ListView(
        padding: EdgeInsets.only(top: 8.h),
        children: [
          if (logic.contactsList.isNotEmpty) _sectionTitle(StrRes.globalSearchContacts),
          ...logic.contactsList.map((e) => _userItem(e)),
          if (logic.groupList.isNotEmpty) _sectionTitle(StrRes.globalSearchGroup),
          ...logic.groupList.map((e) => _groupItem(e)),
          if (logic.textSearchResultItems.isNotEmpty) _sectionTitle(StrRes.globalSearchChatHistory),
          ...logic.textSearchResultItems.map((e) => _searchResultItem(e)),
        ],
      );
    });
  }

  Widget _contactsTab() {
    return Obx(() => _listOrEmpty(
          logic.contactsList,
          (e) => _userItem(e),
        ));
  }

  Widget _groupTab() {
    return Obx(() => _listOrEmpty(
          logic.groupList,
          (e) => _groupItem(e),
        ));
  }

  Widget _chatHistoryTab() {
    return Obx(() => _listOrEmpty(
          logic.textSearchResultItems,
          (e) => _searchResultItem(e),
        ));
  }

  Widget _fileTab() {
    return Obx(() => _listOrEmpty(
          logic.fileMessageList,
          (e) => _messageItem(e),
        ));
  }

  Widget _listOrEmpty<T>(List<T> list, Widget Function(T) builder) {
    if (list.isEmpty) return _emptyView;
    return ListView.builder(
      padding: EdgeInsets.only(top: 8.h),
      itemCount: list.length,
      itemBuilder: (_, index) => builder(list.elementAt(index)),
    );
  }

  Widget _sectionTitle(String title) => Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        child: title.toText..style = Styles.ts_8E9AB0_14sp,
      );

  /// 联系人条目
  Widget _userItem(dynamic info) => _item(
        avatar: AvatarView(
          url: logic.parseFaceURL(info),
          text: logic.parseNickname(info),
          isGroup: false,
        ),
        name: logic.parseNickname(info) ?? '',
        onTap: () => logic.conversationLogic.toChat(
          userID: logic.parseID(info),
          nickname: logic.parseNickname(info),
          faceURL: logic.parseFaceURL(info),
        ),
      );

  /// 群组条目
  Widget _groupItem(GroupInfo info) => _item(
        avatar: AvatarView(
          url: info.faceURL,
          text: info.groupName,
          isGroup: true,
        ),
        name: info.groupName ?? '',
        onTap: () => logic.conversationLogic.toChat(
          groupID: info.groupID,
          nickname: info.groupName,
          faceURL: info.faceURL,
        ),
      );

  /// 聊天记录条目（按会话分组，展示命中的消息数）
  Widget _searchResultItem(SearchResultItems item) => _item(
        avatar: AvatarView(
          url: item.faceURL,
          text: item.showName,
          isGroup: item.conversationType != 1,
        ),
        name: item.showName ?? '',
        subtitle: '${item.messageCount ?? 0} 条相关消息',
        onTap: () {
          final message = item.messageList?.firstOrNull;
          logic.conversationLogic.toChat(
            userID: item.conversationType == 1 ? item.conversationID : null,
            groupID: item.conversationType != 1 ? item.conversationID : null,
            nickname: item.showName,
            faceURL: item.faceURL,
            searchMessage: message,
          );
        },
      );

  /// 文件消息条目
  Widget _messageItem(Message message) => _item(
        avatar: Icon(Icons.insert_drive_file, color: Styles.c_0089FF, size: 28),
        name: message.fileElem?.fileName ?? StrRes.globalSearchChatFile,
        subtitle: message.fileElem?.fileSize != null ? '${message.fileElem!.fileSize} B' : null,
        onTap: () => logic.conversationLogic.toChat(
          userID: message.isSingleChat ? message.sendID : null,
          groupID: message.isSingleChat ? null : message.groupID,
          searchMessage: message,
        ),
      );

  /// 通用列表项（搜索关键字高亮）
  Widget _item({
    required Widget avatar,
    required String name,
    String? subtitle,
    required VoidCallback onTap,
  }) =>
      Ink(
        color: Styles.c_FFFFFF,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: subtitle == null ? 64.h : 72.h,
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Row(
              children: [
                SizedBox(width: 42.w, height: 42.h, child: avatar),
                10.horizontalSpace,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SearchKeywordText(
                        text: name,
                        keyText: logic.searchKey,
                        style: Styles.ts_0C1C33_17sp,
                        keyStyle: Styles.ts_0089FF_17sp,
                      ),
                      if (subtitle != null)
                        subtitle.toText..style = Styles.ts_8E9AB0_14sp,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget get _emptyView => SizedBox(
        width: 1.sw,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            60.verticalSpace,
            StrRes.searchNotFound.toText..style = Styles.ts_8E9AB0_17sp,
          ],
        ),
      );
}
