import { useLatest } from "ahooks";
import { Button } from "antd";
import { t } from "i18next";
import { memo, useRef, useState } from "react";

import CKEditor, { CKEditorRef } from "@/components/CKEditor";
import { getCleanText } from "@/components/CKEditor/utils";
import i18n from "@/i18n";
import { IMSDK } from "@/layout/MainContentWrap";

import SendActionBar from "./SendActionBar";
import { useFileMessage } from "./SendActionBar/useFileMessage";
import { useSendMessage } from "./useSendMessage";

const sendActions = [
  { label: t("placeholder.sendWithEnter"), key: "enter" },
  { label: t("placeholder.sendWithShiftEnter"), key: "enterwithshift" },
];

i18n.on("languageChanged", () => {
  sendActions[0].label = t("placeholder.sendWithEnter");
  sendActions[1].label = t("placeholder.sendWithShiftEnter");
});

const ChatFooter = () => {
  const [html, setHtml] = useState("");
  const latestHtml = useLatest(html);
  const editorRef = useRef<CKEditorRef>(null);

  const { getImageMessage, getVideoMessage, getFileMessage, getStickerMessage } =
    useFileMessage();
  const { sendMessage } = useSendMessage();

  const onChange = (value: string) => {
    setHtml(value);
  };

  const enterToSend = async () => {
    const cleanText = getCleanText(latestHtml.current);
    if (!cleanText) return;
    const message = (await IMSDK.createTextMessage(cleanText)).data;
    setHtml("");
    await sendMessage({ message });
  };

  return (
    <footer className="relative h-full bg-white py-px">
      <div className="flex h-full flex-col border-t border-t-[var(--gap-text)]">
        <SendActionBar
          sendMessage={sendMessage}
          getImageMessage={getImageMessage}
          getVideoMessage={getVideoMessage}
          getFileMessage={getFileMessage}
          getStickerMessage={getStickerMessage}
          insertEmoji={(emoji) => editorRef.current?.insertText(emoji)}
        />
        <div className="relative flex flex-1 flex-col overflow-hidden">
          <CKEditor
            ref={editorRef}
            value={html}
            onEnter={() => void enterToSend()}
            onChange={onChange}
          />
          <div className="flex items-center justify-end py-2 pr-3">
            <Button
              className="w-fit px-6 py-1"
              type="primary"
              onClick={() => void enterToSend()}
            >
              {t("placeholder.send")}
            </Button>
          </div>
        </div>
      </div>
    </footer>
  );
};

export default memo(ChatFooter);
