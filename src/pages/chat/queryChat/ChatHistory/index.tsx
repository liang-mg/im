import { FileSearchOutlined, SearchOutlined } from "@ant-design/icons";
import { MessageItem as MessageItemType, MessageType } from "@openim/wasm-client-sdk";
import { Drawer, Input, Spin, Tabs } from "antd";
import { t } from "i18next";
import { forwardRef, ForwardRefRenderFunction, memo, useEffect, useState } from "react";

import OIMAvatar from "@/components/OIMAvatar";
import { OverlayVisibleHandle, useOverlayVisible } from "@/hooks/useOverlayVisible";
import { IMSDK } from "@/layout/MainContentWrap";
import { useConversationStore, useUserStore } from "@/store";
import { feedbackToast } from "@/utils/common";
import { emit } from "@/utils/events";
import { formatMessageTime } from "@/utils/imCommon";

const TAB_TYPE_MAP: Record<string, MessageType[]> = {
  message: [MessageType.TextMessage],
  image: [MessageType.PictureMessage],
  video: [MessageType.VideoMessage],
  file: [MessageType.FileMessage],
};

const getMessageSummary = (message: MessageItemType): string => {
  switch (message.contentType) {
    case MessageType.TextMessage:
      return message.textElem?.content || message.content || "";
    case MessageType.PictureMessage:
      return t("messageDescription.imageMessage");
    case MessageType.VideoMessage:
      return t("messageDescription.videoMessage");
    case MessageType.FileMessage:
      return t("messageDescription.fileMessage", {
        file: message.fileElem?.fileName || "",
      });
    default:
      return message.content || "";
  }
};

const ChatHistory: ForwardRefRenderFunction<OverlayVisibleHandle, unknown> = (
  _,
  ref,
) => {
  const { isOverlayOpen, closeOverlay } = useOverlayVisible(ref);
  const currentConversation = useConversationStore(
    (state) => state.currentConversation,
  );
  // locale re render
  useUserStore((state) => state.appSettings.locale);

  const [keyword, setKeyword] = useState("");
  const [debouncedKeyword, setDebouncedKeyword] = useState("");
  const [activeTab, setActiveTab] = useState("message");
  const [results, setResults] = useState<MessageItemType[]>([]);
  const [loading, setLoading] = useState(false);

  const tabItems = [
    { key: "message", label: t("placeholder.chat") },
    { key: "image", label: t("placeholder.image") },
    { key: "video", label: t("placeholder.video") },
    { key: "file", label: t("placeholder.file") },
  ];

  useEffect(() => {
    const timer = setTimeout(() => setDebouncedKeyword(keyword.trim()), 300);
    return () => clearTimeout(timer);
  }, [keyword]);

  useEffect(() => {
    if (!isOverlayOpen) {
      setKeyword("");
      setDebouncedKeyword("");
      setResults([]);
    }
  }, [isOverlayOpen]);

  const conversationID = currentConversation?.conversationID;

  useEffect(() => {
    const searchKeyword = debouncedKeyword;
    if (!searchKeyword || !isOverlayOpen || !conversationID) {
      setResults([]);
      setLoading(false);
      return;
    }

    let cancelled = false;
    setLoading(true);
    IMSDK.searchLocalMessages({
      conversationID,
      keywordList: [searchKeyword],
      messageTypeList: TAB_TYPE_MAP[activeTab] ?? TAB_TYPE_MAP.message,
      pageIndex: 1,
      count: 200,
    })
      .then(({ data }) => {
        if (cancelled) return;
        setResults(data.searchResultItems?.[0]?.messageList ?? []);
      })
      .catch((error: unknown) => {
        if (cancelled) return;
        setResults([]);
        feedbackToast({
          error,
          msg: t("toast.getHistoryMessageFailed"),
        });
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });

    return () => {
      cancelled = true;
    };
  }, [debouncedKeyword, activeTab, isOverlayOpen, conversationID]);

  const handleJump = (message: MessageItemType) => {
    if (!conversationID) return;
    closeOverlay();
    // 等抽屉退场动画结束再滚动，避免高亮被抽屉盖住
    setTimeout(() => {
      emit("JUMP_TO_MESSAGE", {
        conversationID,
        clientMsgID: message.clientMsgID,
      });
    }, 280);
  };

  return (
    <Drawer
      title={t("placeholder.messageHistory")}
      placement="right"
      rootClassName="chat-drawer"
      destroyOnClose
      onClose={closeOverlay}
      open={isOverlayOpen}
      maskClassName="opacity-0"
      maskMotion={{ visible: false }}
      width={550}
      getContainer={"#chat-container"}
    >
      <div className="flex h-full flex-col">
        <div className="border-b border-[var(--gap-text)] px-6 pt-1">
          <Tabs activeKey={activeTab} onChange={setActiveTab} items={tabItems} />
        </div>

        <div className="px-6 py-4">
          <Input
            allowClear
            prefix={<SearchOutlined className="text-[var(--sub-text)]" />}
            placeholder={t("placeholder.search")}
            value={keyword}
            onChange={(event) => setKeyword(event.target.value)}
          />
        </div>

        <div className="min-h-0 flex-1 overflow-y-auto">
          {loading ? (
            <div className="flex h-40 items-center justify-center">
              <Spin />
            </div>
          ) : results.length ? (
            results.map((message) => (
              <div
                key={message.clientMsgID}
                className="flex cursor-pointer items-start gap-3 px-6 py-3 transition-colors hover:bg-[var(--primary-active)]"
                onClick={() => handleJump(message)}
              >
                <OIMAvatar
                  size={32}
                  src={message.senderFaceUrl}
                  text={message.senderNickname}
                />
                <div className="min-w-0 flex-1">
                  <div className="flex items-center justify-between gap-2">
                    <span className="truncate text-sm font-medium">
                      {message.senderNickname}
                    </span>
                    <span className="shrink-0 text-xs text-[var(--sub-text)]">
                      {formatMessageTime(message.createTime)}
                    </span>
                  </div>
                  <div className="mt-1 truncate text-sm text-[var(--sub-text)]">
                    {getMessageSummary(message)}
                  </div>
                </div>
              </div>
            ))
          ) : (
            <div className="flex h-full flex-col items-center justify-center pb-24 text-[var(--sub-text)]">
              <FileSearchOutlined className="text-6xl opacity-40" />
              <div className="mt-5 text-sm">{t("empty.noSearchResults")}</div>
            </div>
          )}
        </div>
      </div>
    </Drawer>
  );
};

export default memo(forwardRef(ChatHistory));
