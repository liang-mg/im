import {
  MessageItem,
  MessageStatus,
  OfflinePush,
  SendMessageParams as SdkSendMessageParams,
} from "@openim/wasm-client-sdk";
import { useCallback } from "react";

import { IMSDK } from "@/layout/MainContentWrap";
import { useConversationStore, useUserStore } from "@/store";
import { emit } from "@/utils/events";
import { getConversationContent, getConversationIDByMsg } from "@/utils/imCommon";

import { pushNewMessage, updateOneMessage } from "../useHistoryMessageList";

export type SendMessageParams = Partial<Omit<SdkSendMessageParams, "message">> & {
  message: MessageItem;
  needPush?: boolean;
  /** 图片已在服务器上（如收藏表情包），发送时跳过二次 OSS 上传 */
  notOss?: boolean;
};

export function useSendMessage() {
  const sendMessage = useCallback(
    async ({ recvID, groupID, message, needPush, notOss }: SendMessageParams) => {
      const currentConversation = useConversationStore.getState().currentConversation;
      const sourceID = recvID || groupID;
      const inCurrentConversation =
        currentConversation?.userID === sourceID ||
        currentConversation?.groupID === sourceID ||
        !sourceID;
      needPush = needPush ?? inCurrentConversation;

      if (needPush) {
        pushNewMessage(message);
        emit("CHAT_LIST_SCROLL_TO_BOTTOM");
      }

      // 服务端 shouldPushOffline() 依赖消息里的 IsOfflinePush 开关，
      // 该开关由 SDK 在 sendMessage 传入 offlinePushInfo 时自动设置。
      // 手机端一直传了，web 端之前没传，导致 web 发出的消息永远不触发离线推送。
      const selfInfo = useUserStore.getState().selfInfo;
      const conversationID = getConversationIDByMsg(message);
      const offlinePushInfo: OfflinePush = {
        title: selfInfo?.nickname || selfInfo?.userID || "",
        desc: getConversationContent(message),
        ex: conversationID ? JSON.stringify({ conversationID }) : "",
        iOSPushSound: "default",
        iOSBadgeCount: true,
      };

      const options = {
        recvID: recvID ?? currentConversation?.userID ?? "",
        groupID: groupID ?? currentConversation?.groupID ?? "",
        message,
        offlinePushInfo,
      };

      try {
        const sendFn = notOss ? IMSDK.sendMessageNotOss : IMSDK.sendMessage;
        const { data: successMessage } = await sendFn(options);
        updateOneMessage(successMessage);
      } catch (error) {
        console.error("[sendMessage] 发送失败", error);
        updateOneMessage({
          ...message,
          status: MessageStatus.Failed,
        });
      }
    },
    [],
  );

  return {
    sendMessage,
  };
}
