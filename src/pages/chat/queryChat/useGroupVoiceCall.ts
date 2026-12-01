import { SessionType } from "@openim/wasm-client-sdk";
import { useEffect } from "react";

import { useContactStore, useConversationStore, useUserStore } from "@/store";
import emitter from "@/utils/events";

/**
 * 群通话（发起方，语音/视频）：
 * 监听选人弹窗的 GROUP_VOICE_CALL_INVITE 事件，按 flutter onDialGroup 的
 * invitation 格式弹起完整 RtcCallModal。后续「逐个发邀请信令 → 接听 →
 * 计时 → 挂断写群记录」全部由 RtcCallModal 统一处理，这里不再重复发信令。
 * mediaType 由入口决定，默认 audio 保持原有群语音行为。
 */
export function useGroupVoiceCall() {
  useEffect(() => {
    const onInvite = (params: {
      userIDList: string[];
      mediaType?: "audio" | "video";
    }) => {
      const currentConversation = useConversationStore.getState().currentConversation;
      const selfID = useUserStore.getState().selfInfo.userID;
      const groupID = currentConversation?.groupID;
      if (!groupID) return;

      const inviteeUserIDList = (params.userIDList ?? []).filter(
        (id) => id && id !== selfID,
      );
      if (!inviteeUserIDList.length) return;

      const group = useContactStore
        .getState()
        .groupList.find((item) => item.groupID === groupID);

      // 与 flutter live_controller.onDialGroup 保持一致：
      // sessionType=3(Group)、roomID=groupID、data 里带完整 inviteeUserIDList
      emitter.emit("OPEN_RTC_MODAL", {
        invitation: {
          inviterUserID: selfID,
          inviteeUserIDList,
          groupID,
          roomID: groupID,
          timeout: 30,
          mediaType: params.mediaType === "video" ? "video" : "audio",
          sessionType: SessionType.Group,
          platformID: window.electronAPI?.getPlatform() ?? 5,
        },
        groupInfo: {
          groupName: group?.groupName ?? currentConversation?.showName ?? "",
          faceURL: group?.faceURL ?? currentConversation?.faceURL ?? "",
        },
      });
    };

    emitter.on("GROUP_VOICE_CALL_INVITE", onInvite);
    return () => {
      emitter.off("GROUP_VOICE_CALL_INVITE", onInvite);
    };
  }, []);
}
