import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';

import 'chat_history_search_logic.dart';

class ChatHistorySearchPage extends StatelessWidget {
  final logic = Get.find<ChatHistorySearchLogic>();

  ChatHistorySearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    return TouchCloseSoftKeyboard(
      child: Scaffold(
        backgroundColor: Styles.c_F8F9FA,
        appBar: TitleBar.back(title: logic.conversationInfo.showName),
        body: Column(
          children: [
            Container(
              color: Styles.c_FFFFFF,
              padding: EdgeInsets.fromLTRB(10.w, 8.h, 10.w, 8.h),
              child: SearchBox(
                controller: logic.searchCtrl,
                focusNode: logic.focusNode,
                enabled: true,
                hintText: StrRes.search,
                onCleared: () => logic.focusNode.requestFocus(),
                onSubmitted: (_) => logic.search(reset: true),
              ),
            ),
            _buildTabs(),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }

  /// 分类 Tab（横向可滚动，避免窄屏挤压）
  Widget _buildTabs() => Container(
        height: 46.h,
        decoration: BoxDecoration(
          color: Styles.c_FFFFFF,
          border: BorderDirectional(
            bottom: BorderSide(color: Styles.c_E8EAEF, width: 1),
          ),
        ),
        child: Obx(() => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 6.w),
              child: Row(
                children:
                    List.generate(logic.tabs.length, (i) => _tabItem(i)),
              ),
            )),
      );

  Widget _tabItem(int i) {
    final selected = logic.index.value == i;
    final labelStyle =
        selected ? Styles.ts_0C1C33_17sp : Styles.ts_8E9AB0_17sp;
    return GestureDetector(
      onTap: () => logic.switchTab(i),
      behavior: HitTestBehavior.translucent,
      child: Container(
        height: 46.h,
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            logic.tabs[i].toText..style = labelStyle,
            6.verticalSpace,
            Container(
              height: 3.h,
              width: 20.w,
              decoration: BoxDecoration(
                color: selected ? Styles.c_0C1C33 : Colors.transparent,
                borderRadius: BorderRadius.circular(1.5.r),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList() => Obx(() {
        if (logic.messageList.isEmpty) {
          if (logic.isLoading.value) {
            return const Center(child: CircularProgressIndicator());
          }
          return Center(
            child: (logic.keyword.isEmpty
                    ? StrRes.chatHistoryEmpty.toText
                    : StrRes.searchNotFound.toText)
              ..style = Styles.ts_8E9AB0_17sp,
          );
        }
        return ListView.builder(
          itemCount: logic.messageList.length + 1,
          itemBuilder: (_, index) {
            if (index == logic.messageList.length) {
              // 触底加载更多（延后到帧结束，避免 build 期间改状态）
              if (logic.hasMore.value) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  logic.loadMore();
                });
              }
              return SizedBox(height: 40.h);
            }
            return _item(logic.messageList.elementAt(index));
          },
        );
      });

  Widget _item(Message m) => Ink(
        color: Styles.c_FFFFFF,
        child: InkWell(
          onTap: () => logic.toChat(m),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 40.w,
                  height: 40.h,
                  child: AvatarView(
                    url: logic.faceUrlOf(m),
                    text: logic.nicknameOf(m),
                    isGroup: false,
                  ),
                ),
                10.horizontalSpace,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: logic.nicknameOf(m).toText
                              ..style = Styles.ts_0C1C33_17sp
                              ..maxLines = 1
                              ..overflow = TextOverflow.ellipsis,
                          ),
                          6.horizontalSpace,
                          logic.timeOf(m).toText
                            ..style = Styles.ts_8E9AB0_14sp,
                        ],
                      ),
                      8.verticalSpace,
                      _contentView(m),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _contentView(Message m) {
    // 图片消息展示缩略图，更贴近原图效果
    if (m.contentType == MessageType.picture) {
      final url = logic.pictureUrl(m);
      if (url != null && url.isNotEmpty) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(4.r),
          child: Image.network(
            url,
            width: 110.w,
            height: 110.w,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _textContentView(m),
          ),
        );
      }
    }
    return _textContentView(m);
  }

  Widget _textContentView(Message m) => logic.contentOf(m).toText
    ..style = Styles.ts_0C1C33_17sp
    ..maxLines = 3
    ..overflow = TextOverflow.ellipsis;
}
