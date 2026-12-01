import 'dart:async';

import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';

import '../../../core/controller/app_controller.dart';
import '../../../core/controller/im_controller.dart';
import '../../../routes/app_navigator.dart';
import '../chat_logic.dart';

class ChatSetupLogic extends GetxController {
  final chatLogic = Get.find<ChatLogic>(tag: GetTags.chat);
  final appLogic = Get.find<AppController>();
  final imLogic = Get.find<IMController>();
  late Rx<ConversationInfo> conversationInfo;
  late StreamSubscription ccSub;
  late StreamSubscription fcSub;

  String get conversationID => conversationInfo.value.conversationID;

  bool get isPinned => conversationInfo.value.isPinned == true;

  bool get isNotDisturb => conversationInfo.value.recvMsgOpt != 0;

  /// 消息免打扰开关（0 正常，2 接收在线消息但不推送）
  void switchNotDisturb(bool on) {
    OpenIM.iMManager.conversationManager
        .setConversation(
          conversationID,
          ConversationReq(recvMsgOpt: on ? 2 : 0),
        )
        .then((_) {
      conversationInfo.update((val) => val?.recvMsgOpt = on ? 2 : 0);
    });
  }

  /// 置顶/取消置顶会话
  void switchPinned(bool on) {
    OpenIM.iMManager.conversationManager
        .pinConversation(conversationID: conversationID, isPinned: on)
        .then((_) {
      conversationInfo.update((val) => val?.isPinned = on);
    });
  }

  /// 查找聊天内容：进入聊天记录搜索页
  void findChatContent() => AppNavigator.startChatHistorySearch(
        conversationInfo: conversationInfo.value,
      );

  /// 清空聊天记录：删除该会话全部本地与云端消息
  void clearChatHistory() async {
    final confirm = await Get.dialog(CustomDialog(
      title: StrRes.clearChatHistory,
      rightText: StrRes.delete,
    ));
    if (confirm != true) return;

    await LoadingView.singleton.wrap(asyncFunction: () async {
      await OpenIM.iMManager.conversationManager
          .clearConversationAndDeleteAllMsg(conversationID: conversationID);
    });
    IMViews.showToast(StrRes.clearChatHistory);
  }

  @override
  void onClose() {
    ccSub.cancel();
    fcSub.cancel();
    super.onClose();
  }

  @override
  void onInit() {
    conversationInfo = Rx(Get.arguments['conversationInfo']);
    final sourceID = conversationInfo.value.conversationType == ConversationType.single
        ? conversationInfo.value.userID
        : conversationInfo.value.groupID;
    OpenIM.iMManager.conversationManager
        .getOneConversation(sourceID: sourceID!, sessionType: conversationInfo.value.conversationType!)
        .then((value) {
      conversationInfo.value = value;
    });

    ccSub = imLogic.conversationChangedSubject.listen((newList) {
      for (var newValue in newList) {
        if (newValue.conversationID == conversationID) {
          conversationInfo.update((val) {
            val?.burnDuration = newValue.burnDuration ?? 30;
            val?.isPrivateChat = newValue.isPrivateChat;
            val?.isPinned = newValue.isPinned;

            val?.recvMsgOpt = newValue.recvMsgOpt;
            val?.isMsgDestruct = newValue.isMsgDestruct;
            val?.msgDestructTime = newValue.msgDestructTime;
            val?.showName = newValue.showName;
          });
          break;
        }
      }
    });

    fcSub = imLogic.friendInfoChangedSubject.listen((value) {
      if (conversationInfo.value.userID == value.userID) {
        conversationInfo.update((val) {
          val?.showName = value.getShowName();
          val?.faceURL = value.faceURL;
        });
      }
    });
    super.onInit();
  }

  void createGroup() => AppNavigator.startCreateGroup(defaultCheckedList: [
        UserInfo(
          userID: conversationInfo.value.userID,
          faceURL: conversationInfo.value.faceURL,
          nickname: conversationInfo.value.showName,
        ),
        OpenIM.iMManager.userInfo,
      ]);

  void viewUserInfo() => AppNavigator.startUserProfilePane(
        userID: conversationInfo.value.userID!,
        nickname: conversationInfo.value.showName,
        faceURL: conversationInfo.value.faceURL,
      );
}
