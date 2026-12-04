import { PlusOutlined, SoundFilled, SoundOutlined } from "@ant-design/icons";
import {
  TrackToggle,
  useLocalParticipant,
  useRoomContext,
} from "@livekit/components-react";
import { MessageType, SdkEvent, SessionType } from "@openim/wasm-client-sdk";
import {
  MessageItem,
  SdkEventEnvelope,
  SignalingInvitation,
} from "@openim/wasm-client-sdk/lib/types/entity";
import { useLatest } from "ahooks";
import clsx from "clsx";
import { t } from "i18next";
import { RemoteParticipant, RoomEvent, Track } from "livekit-client";
import { useEffect, useRef } from "react";

import { getRtcConnectData } from "@/api/imApi";
import rtc_accept from "@/assets/images/rtc/rtc_accept.png";
import rtc_camera from "@/assets/images/rtc/rtc_camera.png";
import rtc_camera_off from "@/assets/images/rtc/rtc_camera_off.png";
import rtc_hungup from "@/assets/images/rtc/rtc_hungup.png";
import rtc_mic from "@/assets/images/rtc/rtc_mic.png";
import rtc_mic_off from "@/assets/images/rtc/rtc_mic_off.png";
import { CustomType } from "@/constants";
import { IMSDK } from "@/layout/MainContentWrap";
import { pushNewMessage } from "@/pages/chat/queryChat/useHistoryMessageList";
import { useUserStore } from "@/store";
import {
  type CallRecordState,
  insertCallRecord,
  insertGroupCallRecord,
} from "@/utils/callRecord";
import { feedbackToast } from "@/utils/common";
import emitter, { emit } from "@/utils/events";

import { CounterHandle, ForwardCounter } from "./Counter";
import { AuthData } from "./data";

interface IRtcControlProps {
  isWaiting: boolean;
  isRecv: boolean;
  isConnected: boolean;
  /** 对方是否已进入房间；未进入时只显示等待，不启动计时 */
  hasRemoteParticipant: boolean;
  invitation: SignalingInvitation;
  connectRtc: (data?: AuthData) => void;
  closeOverlay: () => void;
  sendCustomSignal: (
    recvID: string | string[],
    customType: CustomType,
  ) => Promise<void>;
  /** 扬声器（远端音频）是否静音 */
  speakerMuted: boolean;
  onToggleSpeaker: () => void;
}

const isRtcSignal = (
  value: unknown,
): value is { data: SignalingInvitation; customType: CustomType } => {
  if (!value || typeof value !== "object") return false;
  const candidate = value as { data?: unknown; customType?: unknown };
  return Boolean(candidate.data) && typeof candidate.customType === "number";
};
export const RtcControl = ({
  isWaiting,
  isRecv,
  isConnected,
  hasRemoteParticipant,
  invitation,
  connectRtc,
  closeOverlay,
  sendCustomSignal,
  speakerMuted,
  onToggleSpeaker,
}: IRtcControlProps) => {
  const room = useRoomContext();
  const localParticipantState = useLocalParticipant();
  const counterRef = useRef<CounterHandle>(null);
  // 对方"断开"后延迟确认挂断：跨洋网络抖动会让远端被临时判定为离开，
  // 若期间对方重连回来则取消挂断，避免接通后几秒就误挂。
  const pendingHangupTimer = useRef<ReturnType<typeof setTimeout>>();

  const inviterUserID = invitation.inviterUserID;
  const inviteeUserID = invitation.inviteeUserIDList[0];
  const isGroupCall =
    invitation.sessionType === SessionType.Group && Boolean(invitation.groupID);
  // 主叫：群通话要给全部被叫回信令；被叫：只回主叫
  const recvID: string | string[] = isRecv
    ? inviterUserID
    : isGroupCall
    ? invitation.inviteeUserIDList
    : inviteeUserID;
  const isVideoCall = invitation.mediaType === "video";

  const writeCallRecord = async (state: CallRecordState) => {
    // flutter 模型：各方各写一条本地记录，不 sendMessage。人称差异由 state 区分。
    // 时长必须在 room.disconnect() 之前读，否则计时器组件已卸载。
    const duration = counterRef.current?.getTimeSec() ?? 0;
    const mediaType = isVideoCall ? "video" : "audio";
    if (isGroupCall && invitation.groupID) {
      // 群通话：记录写进群会话，sendID 固定为发起人（与单聊记录一致）
      const message = await insertGroupCallRecord({
        state,
        mediaType,
        duration,
        groupID: invitation.groupID,
        inviterUserID,
      });
      if (message) pushNewMessage(message);
      return;
    }
    const message = await insertCallRecord({
      state,
      mediaType,
      duration,
      inviterUserID,
      inviteeUserID,
    });
    if (message) pushNewMessage(message);
  };
  const latestWriteCallRecord = useLatest(writeCallRecord);

  useEffect(() => {
    const acceptHandler = async ({ roomID }: SignalingInvitation) => {
      if (invitation.roomID !== roomID) return;
      const { data } = await getRtcConnectData(
        roomID,
        useUserStore.getState().selfInfo.userID,
      );
      connectRtc(data);
    };
    const rejectHandler = ({ roomID }: SignalingInvitation) => {
      if (invitation.roomID !== roomID) return;
      void latestWriteCallRecord.current("beRejected");
      closeOverlay();
    };
    const hangupHandler = ({ roomID }: SignalingInvitation) => {
      if (invitation.roomID !== roomID) return;
      void latestWriteCallRecord.current("beHangup");
      room.disconnect();
      closeOverlay();
    };
    const cancelHandler = ({ roomID }: SignalingInvitation) => {
      if (invitation.roomID !== roomID) return;
      if (!isWaiting) return;
      void latestWriteCallRecord.current("beCanceled");
      closeOverlay();
    };
    const cancelPendingHangup = () => {
      clearTimeout(pendingHangupTimer.current);
      pendingHangupTimer.current = undefined;
    };

    const participantDisconnectedHandler = (remoteParticipant: RemoteParticipant) => {
      const identity = remoteParticipant.identity;
      if (identity !== inviterUserID && identity !== inviteeUserID) return;
      // 延迟确认：期间对方若重连回来，会触发 ParticipantConnected 取消挂断。
      cancelPendingHangup();
      pendingHangupTimer.current = setTimeout(() => {
        pendingHangupTimer.current = undefined;
        const stillInRoom = Array.from(room.remoteParticipants.values()).some(
          (participant) => participant.identity === identity,
        );
        if (!stillInRoom) {
          room.disconnect();
        }
      }, 6000);
    };

    const participantConnectedHandler = (remoteParticipant: RemoteParticipant) => {
      const identity = remoteParticipant.identity;
      if (identity === inviterUserID || identity === inviteeUserID) {
        cancelPendingHangup();
      }
    };

    const newMessageHandler = ({ data }: SdkEventEnvelope<MessageItem[]>) => {
      data.forEach((message) => {
        if (
          message.contentType === MessageType.CustomMessage &&
          message.customElem?.data
        ) {
          let customData: unknown;
          try {
            customData = JSON.parse(message.customElem.data) as unknown;
          } catch {
            console.warn("[rtc] 跳过非法 JSON 自定义消息", message.clientMsgID);
            return;
          }
          if (!isRtcSignal(customData)) return;
          if (customData.customType === CustomType.CallingAccept) {
            void acceptHandler(customData.data);
          }
          if (customData.customType === CustomType.CallingReject) {
            rejectHandler(customData.data);
          }
          if (customData.customType === CustomType.CallingCancel) {
            cancelHandler(customData.data);
          }
          if (customData.customType === CustomType.CallingHungup) {
            hangupHandler(customData.data);
          }
        }
      });
    };

    IMSDK.on(SdkEvent.OnRecvNewMessages, newMessageHandler);
    room.on(RoomEvent.ParticipantDisconnected, participantDisconnectedHandler);
    room.on(RoomEvent.ParticipantConnected, participantConnectedHandler);
    return () => {
      IMSDK.off(SdkEvent.OnRecvNewMessages, newMessageHandler);
      room.off(RoomEvent.ParticipantDisconnected, participantDisconnectedHandler);
      room.off(RoomEvent.ParticipantConnected, participantConnectedHandler);
      clearTimeout(pendingHangupTimer.current);
      pendingHangupTimer.current = undefined;
    };
  }, [
    closeOverlay,
    connectRtc,
    invitation.roomID,
    inviteeUserID,
    inviterUserID,
    isWaiting,
    latestWriteCallRecord,
    room,
  ]);

  // 通话中邀请新成员：选人框选完 → 给新人发带当前 roomID 的邀请信令，
  // 对方接听后 getRtcConnectData(roomID) 进入同一房间。
  useEffect(() => {
    const addMemberHandler = ({ userIDList }: { userIDList: string[] }) => {
      const selfID = useUserStore.getState().selfInfo.userID;
      const targets = userIDList.filter((id) => id && id !== selfID);
      if (!targets.length) return;
      void sendCustomSignal(targets, CustomType.CallingInvite);
    };
    emitter.on("ADD_RTC_MEMBER_INVITE", addMemberHandler);
    return () => {
      emitter.off("ADD_RTC_MEMBER_INVITE", addMemberHandler);
    };
  }, [sendCustomSignal]);

  const openAddMember = () => {
    emit("OPEN_CHOOSE_MODAL", { type: "ADD_RTC_MEMBER" });
  };

  const hasRecvID = Array.isArray(recvID) ? recvID.length > 0 : Boolean(recvID);

  const hungup = () => {
    if (!hasRecvID) return;
    if (isWaiting) {
      const customType = isRecv ? CustomType.CallingReject : CustomType.CallingCancel;
      void sendCustomSignal(recvID, customType);
      void writeCallRecord(isRecv ? "reject" : "cancel");
      closeOverlay();
      return;
    }
    void sendCustomSignal(recvID, CustomType.CallingHungup);
    void writeCallRecord("hangup");
    room.disconnect();
  };

  const acceptInvitation = async () => {
    if (!recvID) return;
    try {
      await sendCustomSignal(recvID, CustomType.CallingAccept);
      const { data } = await getRtcConnectData(
        invitation.roomID,
        useUserStore.getState().selfInfo.userID,
      );
      connectRtc(data);
    } catch (error) {
      feedbackToast({ msg: t("toast.byInviteUserFailed"), error });
      closeOverlay();
    }
  };

  const controlItemClass =
    "flex cursor-pointer flex-col items-center justify-start !gap-0 !p-0 mx-3";

  return (
    <div className="ignore-drag absolute bottom-[6%] z-10 flex justify-center">
      {!isWaiting && hasRemoteParticipant ? (
        <ForwardCounter
          ref={counterRef}
          className={clsx("absolute -top-8")}
          isConnected={isConnected}
        />
      ) : null}
      {!isWaiting && !hasRemoteParticipant && (
        <div className="absolute -top-8 text-sm text-white">
          {t("placeholder.waitingAnswer")}
        </div>
      )}
      {!isWaiting && (
        <TrackToggle
          className={controlItemClass}
          source={Track.Source.Microphone}
          showIcon={false}
        >
          <img
            width={48}
            src={localParticipantState.isMicrophoneEnabled ? rtc_mic : rtc_mic_off}
            alt=""
          />
          <span className="mt-2 text-xs text-white">{t("placeholder.microphone")}</span>
        </TrackToggle>
      )}
      {/* 扬声器：静音远端音频 */}
      {!isWaiting && (
        <div className={controlItemClass} onClick={onToggleSpeaker}>
          <div className="flex h-12 w-12 items-center justify-center rounded-full bg-white text-[#1e1f22]">
            {speakerMuted ? (
              <SoundFilled className="text-xl" />
            ) : (
              <SoundOutlined className="text-xl" />
            )}
          </div>
          <span className="mt-2 text-xs text-white">
            {speakerMuted ? t("placeholder.speakerOff") : t("placeholder.speakerOn")}
          </span>
        </div>
      )}
      {!isWaiting && isVideoCall && (
        <TrackToggle
          className={controlItemClass}
          source={Track.Source.Camera}
          showIcon={false}
        >
          <img
            width={48}
            src={localParticipantState.isCameraEnabled ? rtc_camera : rtc_camera_off}
            alt=""
          />
          <span className="mt-2 text-xs text-white">{t("placeholder.camera")}</span>
        </TrackToggle>
      )}
      {/* 添加成员：群通话中邀请新人进同一房间 */}
      {!isWaiting && isGroupCall && (
        <div className={controlItemClass} onClick={openAddMember}>
          <div className="flex h-12 w-12 items-center justify-center rounded-full bg-[#3a3d42] text-white">
            <PlusOutlined className="text-xl" />
          </div>
          <span className="mt-2 text-xs text-white">{t("placeholder.addMember")}</span>
        </div>
      )}
      {isRecv && isWaiting && (
        <div className={controlItemClass} onClick={() => void acceptInvitation()}>
          <img width={48} src={rtc_accept} alt="" />
          <span
            className={clsx("mt-2 text-xs text-white", {
              "!text-[var(--sub-text)]": isWaiting,
            })}
          >
            {t("answer")}
          </span>
        </div>
      )}
      <div className={controlItemClass} onClick={hungup}>
        <img width={48} src={rtc_hungup} alt="" />
        <span
          className={clsx("mt-2 text-xs text-white", {
            "!text-[var(--sub-text)]": isWaiting,
          })}
        >
          {isWaiting ? t("cancel") : t("hangUp")}
        </span>
      </div>
    </div>
  );
};
