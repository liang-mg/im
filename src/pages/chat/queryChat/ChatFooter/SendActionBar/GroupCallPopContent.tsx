import { t } from "i18next";
import { memo } from "react";

import call_audio from "@/assets/images/chatFooter/call_audio.png";
import call_video from "@/assets/images/chatFooter/call_video.png";
import { emit } from "@/utils/events";

const callList = [
  {
    mediaType: "video" as const,
    title: t("placeholder.videoCall"),
    icon: call_video,
  },
  {
    mediaType: "audio" as const,
    title: t("placeholder.voiceCall"),
    icon: call_audio,
  },
];

const GroupCallPopContent = ({ closeAllPop }: { closeAllPop?: () => void }) => {
  const startGroupCall = (mediaType: "audio" | "video") => {
    // 群聊语音/视频共用一个入口：弹选人框，选完按 mediaType 发起群通话
    emit("OPEN_CHOOSE_MODAL", {
      type: "GROUP_VOICE_CALL",
      extraData: { mediaType },
    });
    closeAllPop?.();
  };

  return (
    <div className="p-1">
      {callList.map((item) => (
        <div
          className="flex cursor-pointer items-center rounded px-3 py-2 text-xs hover:bg-[var(--primary-active)]"
          key={item.mediaType}
          onClick={() => startGroupCall(item.mediaType)}
        >
          <img width={20} src={item.icon} alt={item.title} />
          <div className="ml-3 text-[#515E70]">{item.title}</div>
        </div>
      ))}
    </div>
  );
};

export default memo(GroupCallPopContent);
