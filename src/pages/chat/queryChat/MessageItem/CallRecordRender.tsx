import { VideoCameraOutlined } from "@ant-design/icons";
import clsx from "clsx";
import { t } from "i18next";
import { FC } from "react";

import callHandset from "@/assets/images/messageItem/call_handset.png";
import type { CallRecordState } from "@/utils/callRecord";
import { parseCallRecord } from "@/utils/callRecord";

import { IMessageItemProps } from ".";
import CatchMessageRender from "./CatchMsgRenderer";
import styles from "./message-item.module.scss";

const CallRecordRender: FC<IMessageItemProps> = ({ message, isSender }) => {
  const data = parseCallRecord(message.customElem?.data);
  if (!data) {
    return <CatchMessageRender />;
  }

  const isVideo = data.mediaType === "video";
  // 语音用手绘听筒；视频保持原摄像头图标
  const iconNode = isVideo ? (
    <VideoCameraOutlined className="text-base" />
  ) : (
    <img src={callHandset} alt="" className="h-[18px] w-[18px] object-contain" />
  );

  // 与 flutter parseCustomMessage 的 state -> 文案映射一致：
  // 文案由记录自身携带的 state 决定，不随"看的人"翻转，也不依赖 isSender。
  const durationText = `${t("placeholder.callTime")} ${data.durationText}`;
  const stateText: Record<CallRecordState, string> = {
    hangup: durationText,
    beHangup: durationText,
    cancel: t("placeholder.callCanceled"),
    beCanceled: t("placeholder.callPeerCanceled"),
    reject: t("placeholder.callRejected"),
    beRejected: t("placeholder.callPeerRejected"),
    timeout: t("placeholder.callTimeout"),
  };

  // 图标放在靠近头像的一侧：自己发的在文字右边，对方发的在文字左边
  return (
    <div
      className={clsx(
        styles.bubble,
        "flex items-center gap-2 !px-3 !py-2 text-sm text-[var(--text)]",
      )}
    >
      {!isSender && iconNode}
      <span>{stateText[data.state]}</span>
      {isSender && iconNode}
    </div>
  );
};

export default CallRecordRender;
