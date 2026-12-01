import { PlusOutlined } from "@ant-design/icons";
import { Spin, Upload, UploadProps } from "antd";
import clsx from "clsx";
import { useEffect, useRef, useState } from "react";

import emojiPop from "@/assets/images/chatFooter/emoji_pop.png";
import emojiPopActive from "@/assets/images/chatFooter/emoji_pop_active.png";
import favorite from "@/assets/images/chatFooter/favorite.png";
import favoriteActive from "@/assets/images/chatFooter/favorite_active.png";
import { uploadFile } from "@/utils/imCommon";

import type { FileWithPath } from "../useFileMessage";

type UploadRequestOption = Parameters<NonNullable<UploadProps["customRequest"]>>[0];

interface EmojiItem {
  emoji: string;
  annotation: string;
  group: number;
  order: number;
}

export interface StickerItem {
  name: string;
  url: string;
  size?: number;
  type?: string;
}

const STICKER_STORAGE_KEY = "chat_custom_stickers";
const GROUP_COUNT = 10;

const FALLBACK_EMOJIS: EmojiItem[] = [
  "😀",
  "😃",
  "😄",
  "😁",
  "😆",
  "😅",
  "😂",
  "🤣",
  "😊",
  "😇",
  "🙂",
  "🙃",
  "😉",
  "😌",
  "😍",
  "🥰",
  "😘",
  "😗",
].map((emoji, index) => ({
  emoji,
  annotation: emoji,
  group: 0,
  order: index,
}));

const readStickers = (): StickerItem[] => {
  try {
    const raw = localStorage.getItem(STICKER_STORAGE_KEY);
    const parsed: unknown = raw ? JSON.parse(raw) : [];
    return Array.isArray(parsed)
      ? (parsed.filter(
          (item) =>
            typeof item === "object" &&
            item !== null &&
            typeof (item as StickerItem).url === "string",
        ) as StickerItem[])
      : [];
  } catch {
    return [];
  }
};

interface EmojiPanelProps {
  onSelectEmoji: (emoji: string) => void;
  onSendSticker: (sticker: StickerItem) => void;
  closePop: () => void;
}

const EmojiPanel = ({ onSelectEmoji, onSendSticker, closePop }: EmojiPanelProps) => {
  const [emojis, setEmojis] = useState<EmojiItem[]>(FALLBACK_EMOJIS);
  const [activeGroup, setActiveGroup] = useState(0);
  const [activeTab, setActiveTab] = useState<"emoji" | "sticker">("emoji");
  const [stickers, setStickers] = useState<StickerItem[]>(readStickers);
  const [uploading, setUploading] = useState(false);
  const stickerRef = useRef(stickers);
  stickerRef.current = stickers;

  useEffect(() => {
    const url = new URL("emojis.json", document.baseURI).toString();
    fetch(url)
      .then((response) => (response.ok ? response.json() : Promise.reject()))
      .then((data: EmojiItem[]) => {
        if (Array.isArray(data) && data.length) setEmojis(data);
      })
      .catch(() => {
        // 离线或打包环境下加载失败时保留内置表情
      });
  }, []);

  const groupTabs = Array.from({ length: GROUP_COUNT }, (_, group) => {
    const first = emojis.find((item) => item.group === group);
    return { group, icon: first?.emoji ?? "😀" };
  }).filter((tab) => emojis.some((item) => item.group === tab.group));

  const currentEmojis = emojis.filter((item) => item.group === activeGroup);

  const uploadSticker = (options: UploadRequestOption) => {
    if (!(options.file instanceof File)) return;
    const file = options.file as FileWithPath;
    void (async () => {
      setUploading(true);
      try {
        let filePath = file.path;
        if (window.electronAPI && !filePath) {
          filePath = await window.electronAPI.saveFileToDisk({ file, sync: true });
        }
        const { data } = await uploadFile(file, filePath);
        const next = [
          ...stickerRef.current,
          {
            name: file.name,
            url: data.url,
            size: file.size,
            type: file.type || "image/png",
          },
        ];
        stickerRef.current = next;
        setStickers(next);
        localStorage.setItem(STICKER_STORAGE_KEY, JSON.stringify(next));
        options.onSuccess?.(data);
      } catch (error) {
        options.onError?.(error as Error);
      } finally {
        setUploading(false);
      }
    })();
  };

  return (
    <div className="w-[540px] overflow-hidden rounded-lg border border-[var(--gap-text)] bg-white shadow-lg">
      {activeTab === "emoji" ? (
        <>
          <div className="flex items-center gap-1 border-b border-[var(--gap-text)] px-3 py-2">
            {groupTabs.map((tab) => (
              <button
                key={tab.group}
                className={clsx(
                  "flex h-8 w-8 items-center justify-center rounded text-lg",
                  activeGroup === tab.group
                    ? "border-b-2 border-[var(--primary)] bg-[var(--primary-active)]"
                    : "hover:bg-[var(--primary-active)]",
                )}
                onClick={() => setActiveGroup(tab.group)}
                title={`group ${tab.group}`}
              >
                {tab.icon}
              </button>
            ))}
          </div>
          <div className="grid h-[260px] grid-cols-9 content-start gap-1 overflow-y-auto p-3">
            {currentEmojis.map((item, index) => (
              <button
                key={`${item.group}-${item.order}-${index}`}
                className="flex h-9 w-9 items-center justify-center rounded text-xl hover:bg-[var(--primary-active)]"
                title={item.annotation}
                onClick={() => onSelectEmoji(item.emoji)}
              >
                {item.emoji}
              </button>
            ))}
          </div>
        </>
      ) : (
        <div className="grid h-[300px] grid-cols-6 content-start gap-3 overflow-y-auto p-4">
          <Upload showUploadList={false} accept="image/*" customRequest={uploadSticker}>
            <div className="flex h-14 w-14 items-center justify-center rounded-lg bg-[var(--chat-bubble)] text-2xl text-[var(--sub-text)] hover:bg-[var(--primary-active)]">
              {uploading ? <Spin size="small" /> : <PlusOutlined />}
            </div>
          </Upload>
          {stickers.map((sticker, index) => (
            <img
              key={`${sticker.url}-${index}`}
              src={sticker.url}
              alt={sticker.name}
              title={sticker.name}
              className="h-14 w-14 cursor-pointer rounded-lg object-cover hover:opacity-80"
              onClick={() => {
                onSendSticker(sticker);
                closePop();
              }}
            />
          ))}
        </div>
      )}

      <div className="flex items-center gap-2 border-t border-[var(--gap-text)] px-4 py-2">
        <button
          onClick={() => setActiveTab("emoji")}
          className={clsx(
            "flex h-8 w-8 items-center justify-center rounded",
            activeTab === "emoji" && "bg-[var(--primary-active)]",
          )}
        >
          <img
            src={activeTab === "emoji" ? emojiPopActive : emojiPop}
            width={20}
            alt="emoji"
          />
        </button>
        <button
          onClick={() => setActiveTab("sticker")}
          className={clsx(
            "flex h-8 w-8 items-center justify-center rounded",
            activeTab === "sticker" && "bg-[var(--primary-active)]",
          )}
        >
          <img
            src={activeTab === "sticker" ? favoriteActive : favorite}
            width={20}
            alt="sticker"
          />
        </button>
      </div>
    </div>
  );
};

export default EmojiPanel;
