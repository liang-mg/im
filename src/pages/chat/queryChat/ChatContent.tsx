import { Layout, Spin } from "antd";
import clsx from "clsx";
import { memo, useEffect, useRef, useState } from "react";
import { Virtuoso, VirtuosoHandle } from "react-virtuoso";

import { SystemMessageTypes } from "@/constants/im";
import { useUserStore } from "@/store";
import emitter from "@/utils/events";

import MessageItem from "./MessageItem";
import NotificationMessage from "./NotificationMessage";
import { useHistoryMessageList } from "./useHistoryMessageList";

const ChatContent = () => {
  const virtuoso = useRef<VirtuosoHandle>(null);
  const highlightTimer = useRef<ReturnType<typeof setTimeout>>();
  const selfUserID = useUserStore((state) => state.selfInfo.userID);
  const [highlightID, setHighlightID] = useState<string>();

  const scrollToBottom = () => {
    setTimeout(() => {
      virtuoso.current?.scrollToIndex({
        index: 9999,
        align: "end",
        behavior: "auto",
      });
    });
  };

  const { SPLIT_COUNT, conversationID, loadState, moreOldLoading, getMoreOldMessages } =
    useHistoryMessageList();

  useEffect(() => {
    emitter.on("CHAT_LIST_SCROLL_TO_BOTTOM", scrollToBottom);
    return () => {
      emitter.off("CHAT_LIST_SCROLL_TO_BOTTOM", scrollToBottom);
    };
  }, []);

  useEffect(() => {
    const locateMessage = (clientMsgID: string) => {
      const index = loadState.messageList.findIndex(
        (item) => item.clientMsgID === clientMsgID,
      );
      if (index < 0) return;
      virtuoso.current?.scrollToIndex({
        index,
        align: "center",
        behavior: "smooth",
      });
      setHighlightID(clientMsgID);
      clearTimeout(highlightTimer.current);
      highlightTimer.current = setTimeout(() => setHighlightID(undefined), 2500);
    };
    emitter.on("LOCATE_MESSAGE", locateMessage);
    return () => {
      emitter.off("LOCATE_MESSAGE", locateMessage);
    };
  }, [loadState.messageList]);

  useEffect(() => () => clearTimeout(highlightTimer.current), []);

  const loadMoreMessage = () => {
    if (!loadState.hasMoreOld || moreOldLoading) return;

    getMoreOldMessages();
  };

  return (
    <Layout.Content
      className="relative flex h-full overflow-hidden !bg-white"
      id="chat-main"
    >
      {loadState.initLoading ? (
        <div className="flex h-full w-full items-center justify-center bg-white pt-1">
          <Spin spinning />
        </div>
      ) : (
        <Virtuoso
          id="chat-list"
          className="w-full overflow-x-hidden"
          followOutput="smooth"
          firstItemIndex={loadState.firstItemIndex}
          initialTopMostItemIndex={SPLIT_COUNT - 1}
          startReached={loadMoreMessage}
          ref={virtuoso}
          data={loadState.messageList}
          components={{
            Header: () =>
              loadState.hasMoreOld ? (
                <div
                  className={clsx(
                    "flex justify-center py-2 opacity-0",
                    moreOldLoading && "opacity-100",
                  )}
                >
                  <Spin />
                </div>
              ) : null,
          }}
          computeItemKey={(_, item) => item.clientMsgID}
          itemContent={(_, message) => (
            <div
              className={clsx(
                highlightID === message.clientMsgID && "message-locate-highlight",
              )}
            >
              {SystemMessageTypes.includes(message.contentType) ? (
                <NotificationMessage key={message.clientMsgID} message={message} />
              ) : (
                <MessageItem
                  key={message.clientMsgID}
                  conversationID={conversationID}
                  message={message}
                  messageUpdateFlag={`${message.senderNickname ?? ""}${
                    message.senderFaceUrl ?? ""
                  }`}
                  isSender={selfUserID === message.sendID}
                />
              )}
            </div>
          )}
        />
      )}
    </Layout.Content>
  );
};

export default memo(ChatContent);
