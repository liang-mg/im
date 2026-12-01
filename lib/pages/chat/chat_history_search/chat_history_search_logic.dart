import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';

import '../../../routes/app_navigator.dart';
import '../chat_logic.dart';

/// 聊天记录搜索：关键字 + 分类（全部/文件/图片与视频/链接/音乐与音频/日期）
class ChatHistorySearchLogic extends GetxController {
  late ConversationInfo conversationInfo;
  final searchCtrl = TextEditingController();
  final focusNode = FocusNode();
  final messageList = <Message>[].obs;
  final index = 0.obs;
  final isLoading = false.obs;
  final hasMore = true.obs;

  int pageIndex = 1;
  static const pageCount = 20;
  String keyword = '';
  int searchTimePosition = 0;
  int searchTimePeriod = 0;

  String get conversationID => conversationInfo.conversationID;
  bool get isGroup => conversationInfo.conversationType != ConversationType.single;

  List<String> get tabs => [
        StrRes.chatHistoryAll,
        StrRes.chatHistoryFile,
        StrRes.chatHistoryImageVideo,
        StrRes.chatHistoryLink,
        StrRes.chatHistoryAudio,
        StrRes.chatHistoryDate,
      ];

  @override
  void onInit() {
    conversationInfo = Get.arguments['conversationInfo'];
    searchCtrl.addListener(_onKeywordChanged);
    search(reset: true);
    super.onInit();
  }

  @override
  void onClose() {
    searchCtrl.removeListener(_onKeywordChanged);
    searchCtrl.dispose();
    focusNode.dispose();
    super.onClose();
  }

  void _onKeywordChanged() {
    final value = searchCtrl.text.trim();
    if (value == keyword) return;
    keyword = value;
    search(reset: true);
  }

  /// SDK 要求 keywordList 与 messageTypeList 不能同时为空，
  /// 所以「全部」也要给一个包含常规消息类型的列表
  static const _allTypes = [
    MessageType.text,
    MessageType.atText,
    MessageType.picture,
    MessageType.voice,
    MessageType.video,
    MessageType.file,
    MessageType.location,
    MessageType.card,
    MessageType.custom,
  ];

  /// 真正下发给 SDK 的关键字列表
  ///
  /// SDK 内部只支持 [text, atText, file] 三种类型带关键字检索（见 SearchContentType），
  /// 图片/视频/语音一旦带关键字会被全部过滤掉，因此这几种分类只能按类型浏览。
  List<String> get _keywords {
    final searchable = index.value == 0 || index.value == 3 || index.value == 5;
    if (!searchable || keyword.isEmpty) return const [];
    return [keyword];
  }

  /// 当前分类对应的消息类型过滤
  List<int> get _typeFilter {
    switch (index.value) {
      case 1:
        return const [MessageType.file];
      case 2:
        return const [MessageType.picture, MessageType.video];
      case 3:
        // SDK 没有「链接」类型，先取文本再按 URL 特征过滤
        return const [MessageType.text, MessageType.atText];
      case 4:
        return const [MessageType.voice];
      default:
        // 全部 / 日期：不限类型
        return _allTypes;
    }
  }

  void switchTab(int i) {
    if (i == 5) {
      _pickDateRange();
      return;
    }
    if (i == index.value) return;
    index.value = i;
    searchTimePosition = 0;
    searchTimePeriod = 0;
    search(reset: true);
  }

  /// 日期筛选：今天 / 最近 7 天 / 最近 30 天
  Future<void> _pickDateRange() async {
    final choice = await showModalBottomSheet<int>(
      context: Get.context!,
      backgroundColor: Styles.c_FFFFFF,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dateOption(ctx, StrRes.chatHistoryToday, 0),
            _dateOption(ctx, StrRes.chatHistoryLast7, 6),
            _dateOption(ctx, StrRes.chatHistoryLast30, 29),
          ],
        ),
      ),
    );
    if (choice == null) return;

    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: choice));
    // OpenIM 的时间参数单位为秒
    searchTimePosition = start.millisecondsSinceEpoch ~/ 1000;
    searchTimePeriod = (choice + 1) * 86400;
    index.value = 5;
    search(reset: true);
  }

  Widget _dateOption(BuildContext ctx, String text, int days) => ListTile(
        title: text.toText..style = Styles.ts_0C1C33_17sp,
        onTap: () => Navigator.of(ctx).pop(days),
      );

  int _token = 0;

  Future<void> search({bool reset = false}) async {
    if (reset) {
      _token++;
      pageIndex = 1;
      hasMore.value = true;
      messageList.clear();
    } else if (isLoading.value || !hasMore.value) {
      return;
    }

    final token = _token;
    isLoading.value = true;
    try {
      // 本地二次过滤可能把整页都过滤掉，最多多翻 3 页避免出现空白页
      for (var attempt = 0; attempt < 3; attempt++) {
        final result = await OpenIM.iMManager.messageManager.searchLocalMessages(
          conversationID: conversationID,
          keywordList: _keywords,
          messageTypeList: _typeFilter,
          searchTimePosition: searchTimePosition,
          searchTimePeriod: searchTimePeriod,
          pageIndex: pageIndex,
          count: pageCount,
        );
        // 有新搜索发起，丢弃本次过期结果
        if (token != _token) return;

        final raw = (result.searchResultItems ?? const <SearchResultItems>[])
            .map((e) => e.messageList ?? <Message>[])
            .expand((e) => e)
            .toList();

        if (raw.length < pageCount) hasMore.value = false;
        pageIndex++;

        final messages = _filter(raw);
        if (messages.isNotEmpty || !hasMore.value) {
          messageList.addAll(messages);
          break;
        }
      }
    } catch (e) {
      if (token == _token) IMViews.showToast(e.toString());
    } finally {
      if (token == _token) isLoading.value = false;
    }
  }

  Future<void> loadMore() => search();

  /// 本地补过滤：SDK 只能在文本类消息里按关键字匹配
  List<Message> _filter(List<Message> messages) {
    // 通话记录不再作为聊天记录展示
    var list = messages
        .where((m) => IMUtils.parseCustomMessage(m)?['viewType'] != CustomMessageType.call)
        .toList();
    if (index.value == 1 && keyword.isNotEmpty) {
      final key = keyword.toLowerCase();
      list = list.where((m) {
        return (m.fileElem?.fileName ?? '').toLowerCase().contains(key);
      }).toList();
    }
    if (index.value == 3) {
      list = list.where(_isLinkMessage).toList();
    }
    return list;
  }

  bool _isLinkMessage(Message m) {
    final content = m.textElem?.content ?? m.atTextElem?.text ?? '';
    return content.contains('http://') ||
        content.contains('https://') ||
        content.contains('www.');
  }

  /// 消息内容摘要
  String contentOf(Message m) {
    switch (m.contentType) {
      case MessageType.text:
        return m.textElem?.content ?? '';
      case MessageType.atText:
        return m.atTextElem?.text ?? '';
      case MessageType.picture:
        return '[${StrRes.picture}]';
      case MessageType.video:
        return '[${StrRes.video}]';
      case MessageType.voice:
        return '[${StrRes.voice}]';
      case MessageType.file:
        return '[${StrRes.file}] ${m.fileElem?.fileName ?? ''}';
      case MessageType.location:
        return '[${StrRes.location}]';
      default:
        return '[${StrRes.message}]';
    }
  }

  /// 图片缩略图地址
  String? pictureUrl(Message m) =>
      m.pictureElem?.sourcePicture?.url ?? m.pictureElem?.snapshotPicture?.url;

  String nicknameOf(Message m) =>
      isGroup ? (m.senderNickname ?? '') : (conversationInfo.showName ?? '');

  String? faceUrlOf(Message m) =>
      isGroup ? m.senderFaceUrl : conversationInfo.faceURL;

  String timeOf(Message m) => IMUtils.getChatTimeline(m.sendTime ?? 0);

  /// 点击搜索结果：回到下面已经打开的聊天页并定位到该消息
  void toChat(Message m) {
    final chatLogic =
        Get.isRegistered<ChatLogic>(tag: GetTags.chat) ? Get.find<ChatLogic>(tag: GetTags.chat) : null;
    if (chatLogic != null && chatLogic.conversationInfo.conversationID == conversationID) {
      // 关掉「查找聊天内容」和「聊天信息」两层，回到下面已打开的聊天页
      Get.back();
      Get.back();
      chatLogic.locateMessage(m);
      return;
    }
    // 兜底：聊天页已被销毁时重新打开并定位
    AppNavigator.startChat(
      conversationInfo: conversationInfo,
      searchMessage: m,
    );
  }
}
