import { MessageItem } from "@openim/wasm-client-sdk";
import { Popover, PopoverProps, Upload, UploadProps } from "antd";
import { TooltipPlacement } from "antd/es/tooltip";
import clsx from "clsx";
import i18n, { t } from "i18next";
import { memo, ReactNode, useState } from "react";

import card from "@/assets/images/chatFooter/card.png";
import emoji from "@/assets/images/chatFooter/emoji.png";
import file from "@/assets/images/chatFooter/file.png";
import group_call from "@/assets/images/chatFooter/group_call.png";
import image from "@/assets/images/chatFooter/image.png";
import rtc from "@/assets/images/chatFooter/rtc.png";
import video from "@/assets/images/chatFooter/video.png";
import { IMSDK } from "@/layout/MainContentWrap";
import { useConversationStore } from "@/store";
import { feedbackToast } from "@/utils/common";

import { SendMessageParams } from "../useSendMessage";
import CallPopContent from "./CallPopContent";
import type { StickerItem } from "./EmojiPanel";
import EmojiPanel from "./EmojiPanel";
import GroupCallPopContent from "./GroupCallPopContent";
import ShareCardModal, { ShareCardFriend } from "./ShareCardModal";

type UploadRequestOption = Parameters<NonNullable<UploadProps["customRequest"]>>[0];
type ActionKey = "emoji" | "image" | "video" | "card" | "file" | "rtc" | "groupCall";

interface SendAction {
  key: ActionKey;
  title: string;
  icon: string;
  accept?: string;
  placement?: TooltipPlacement;
}

const actionTitleKeys: Record<ActionKey, string> = {
  emoji: "placeholder.emoji",
  image: "placeholder.image",
  video: "placeholder.video",
  card: "placeholder.card",
  file: "placeholder.file",
  rtc: "placeholder.call",
  groupCall: "placeholder.call",
};

const sendActionList: SendAction[] = [
  { key: "emoji", title: t("placeholder.emoji"), icon: emoji, placement: "top" },
  { key: "image", title: t("placeholder.image"), icon: image, accept: "image/*" },
  { key: "video", title: t("placeholder.video"), icon: video, accept: "video/*" },
  { key: "card", title: t("placeholder.card"), icon: card, placement: "top" },
  { key: "file", title: t("placeholder.file"), icon: file, accept: "*/*" },
  { key: "rtc", title: t("placeholder.call"), icon: rtc, placement: "top" },
  {
    key: "groupCall",
    title: t("placeholder.call"),
    icon: group_call,
    placement: "top",
  },
];

i18n.on("languageChanged", () => {
  sendActionList.forEach((action) => {
    action.title = t(actionTitleKeys[action.key]);
  });
});

interface SendActionBarProps {
  sendMessage: (params: SendMessageParams) => Promise<void>;
  getImageMessage: (file: File) => Promise<MessageItem>;
  getVideoMessage: (file: File) => Promise<MessageItem>;
  getFileMessage: (file: File) => Promise<MessageItem>;
  getStickerMessage: (sticker: StickerItem) => Promise<MessageItem>;
  insertEmoji: (emoji: string) => void;
}

const SendActionBar = ({
  sendMessage,
  getImageMessage,
  getVideoMessage,
  getFileMessage,
  getStickerMessage,
  insertEmoji,
}: SendActionBarProps) => {
  const [openAction, setOpenAction] = useState<ActionKey | null>(null);
  const [shareCardOpen, setShareCardOpen] = useState(false);
  const isGroupSession = useConversationStore((state) =>
    Boolean(state.currentConversation?.groupID),
  );

  const closePop = () => setOpenAction(null);

  const uploadHandlers: Record<
    "image" | "video" | "file",
    (options: UploadRequestOption) => void
  > = {
    image: makeUploadHandler("image"),
    video: makeUploadHandler("video"),
    file: makeUploadHandler("file"),
  };

  function makeUploadHandler(kind: "image" | "video" | "file") {
    return (options: UploadRequestOption) => {
      if (!(options.file instanceof File)) return;
      const selectedFile = options.file;
      void (async () => {
        try {
          const message =
            kind === "image"
              ? await getImageMessage(selectedFile)
              : kind === "video"
              ? await getVideoMessage(selectedFile)
              : await getFileMessage(selectedFile);
          await sendMessage({ message });
          options.onSuccess?.(message);
        } catch (error) {
          options.onError?.(error as Error);
          feedbackToast({ error });
        }
      })();
    };
  }

  const getUploadHandler = (key: ActionKey) => {
    if (key === "image") return uploadHandlers.image;
    if (key === "video") return uploadHandlers.video;
    return uploadHandlers.file;
  };

  const sendCards = async (friends: ShareCardFriend[]) => {
    for (const friend of friends) {
      try {
        const message = (
          await IMSDK.createCardMessage({
            userID: friend.userID,
            nickname: friend.nickname,
            faceURL: friend.faceURL,
            ex: "",
          })
        ).data;
        await sendMessage({ message });
      } catch (error) {
        feedbackToast({ error });
      }
    }
  };

  const sendSticker = async (sticker: StickerItem) => {
    try {
      const message = await getStickerMessage(sticker);
      // 表情包已上传到服务器，跳过 SDK 的二次 OSS 上传
      await sendMessage({ message, notOss: true });
    } catch (error) {
      console.error("[sticker] 表情包发送失败", error);
      feedbackToast({ error });
    }
  };

  const renderPopContent = (key: ActionKey): ReactNode => {
    if (key === "emoji") {
      return (
        <EmojiPanel
          onSelectEmoji={insertEmoji}
          onSendSticker={(sticker) => void sendSticker(sticker)}
          closePop={closePop}
        />
      );
    }
    if (key === "card") {
      return null;
    }
    if (key === "groupCall") {
      return <GroupCallPopContent closeAllPop={closePop} />;
    }
    return <CallPopContent closeAllPop={closePop} />;
  };

  return (
    <div className="flex items-center px-4.5 pt-2">
      {sendActionList.map((action) => {
        if (action.key === "rtc" && isGroupSession) {
          return null;
        }
        if (action.key === "groupCall" && !isGroupSession) {
          return null;
        }

        const button = (
          <div
            className={clsx("flex cursor-pointer items-center", {
              "mr-5": !action.accept,
            })}
          >
            <img src={action.icon} width={20} alt={action.title} />
          </div>
        );

        if (action.accept) {
          return (
            <Upload
              key={action.key}
              showUploadList={false}
              customRequest={getUploadHandler(action.key)}
              accept={action.accept}
              multiple
              className="mr-5 flex"
            >
              {button}
            </Upload>
          );
        }

        if (action.key === "card") {
          return (
            <div
              key={action.key}
              className="mr-5 flex cursor-pointer items-center"
              onClick={() => setShareCardOpen(true)}
            >
              <img src={action.icon} width={20} alt={action.title} />
            </div>
          );
        }

        const popProps: PopoverProps = {
          placement: action.placement ?? "top",
          content: renderPopContent(action.key),
          title: null,
          arrow: false,
          trigger: "click",
          open: openAction === action.key,
          onOpenChange: (visible) => setOpenAction(visible ? action.key : null),
        };

        return (
          <Popover key={action.key} {...popProps}>
            {button}
          </Popover>
        );
      })}
      <ShareCardModal
        open={shareCardOpen}
        onCancel={() => setShareCardOpen(false)}
        onConfirm={async (friends) => {
          await sendCards(friends);
          setShareCardOpen(false);
        }}
      />
    </div>
  );
};

export default memo(SendActionBar);
