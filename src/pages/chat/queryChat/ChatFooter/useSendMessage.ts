import {
  MessageItem,
  MessageStatus,
  SendMessageParams as SdkSendMessageParams,
} from "@openim/wasm-client-sdk";
import { useCallback } from "react";

import { IMSDK } from "@/layout/MainContentWrap";
import { useConversationStore } from "@/store";
import { emit } from "@/utils/events";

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

      const options = {
        recvID: recvID ?? currentConversation?.userID ?? "",
        groupID: groupID ?? currentConversation?.groupID ?? "",
        message,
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
