import "@livekit/components-styles";

import { LiveKitRoom } from "@livekit/components-react";
import { SessionType } from "@openim/wasm-client-sdk";
import { t } from "i18next";
import {
  forwardRef,
  ForwardRefRenderFunction,
  useCallback,
  useEffect,
  useMemo,
  useRef,
  useState,
} from "react";

import DraggableModalWrap from "@/components/DraggableModalWrap";
import { CustomType } from "@/constants";
import { OverlayVisibleHandle, useOverlayVisible } from "@/hooks/useOverlayVisible";
import { IMSDK } from "@/layout/MainContentWrap";
import { pushNewMessage } from "@/pages/chat/queryChat/useHistoryMessageList";
import { useUserStore } from "@/store";
import { insertCallRecord, insertGroupCallRecord } from "@/utils/callRecord";
import { feedbackToast } from "@/utils/common";

import { AuthData, InviteData } from "./data";
import { RtcLayout } from "./RtcLayout";

interface IRtcCallModalProps {
  inviteData: InviteData;
}

const RtcCallModal: ForwardRefRenderFunction<
  OverlayVisibleHandle,
  IRtcCallModalProps
> = ({ inviteData }, ref) => {
  const { invitation } = inviteData;
  const [connect, setConnect] = useState(false);
  const [isConnected, setIsConnected] = useState(false);
  const [authData, setAuthData] = useState<AuthData>({
    serverUrl: "",
    token: "",
  });
  const selfID = useUserStore((state) => state.selfInfo.userID);
  const { isOverlayOpen, closeOverlay } = useOverlayVisible(ref);
  const timer = useRef<ReturnType<typeof setTimeout>>();
  const disconnectTimer = useRef<ReturnType<typeof setTimeout>>();

  const isRecv = selfID !== invitation?.inviterUserID;
  const isGroupCall =
    invitation?.sessionType === SessionType.Group && Boolean(invitation?.groupID);
  /** 群通话：主叫要给全部被叫逐个发信令；单聊：只有一个被叫 */
  const signalRecvIDs = useMemo(
    () =>
      isGroupCall
        ? invitation?.inviteeUserIDList ?? []
        : (invitation?.inviteeUserIDList ?? []).slice(0, 1),
    [invitation?.inviteeUserIDList, isGroupCall],
  );

  /** 按会话类型写记录：群聊写进群会话（sendID=发起人），单聊写进单聊会话 */
  const writeCallRecordBySession = useCallback(
    async (state: "timeout") => {
      const mediaType = invitation?.mediaType === "video" ? "video" : "audio";
      if (isGroupCall && invitation?.groupID) {
        const message = await insertGroupCallRecord({
          state,
          mediaType,
          duration: 0,
          groupID: invitation.groupID,
          inviterUserID: invitation?.inviterUserID ?? "",
        });
        if (message) pushNewMessage(message);
        return;
      }
      const message = await insertCallRecord({
        state,
        mediaType,
        duration: 0,
        inviterUserID: invitation?.inviterUserID ?? "",
        inviteeUserID: invitation?.inviteeUserIDList[0] ?? "",
      });
      if (message) pushNewMessage(message);
    },
    [invitation, isGroupCall],
  );

  const clearTimer = useCallback(() => clearTimeout(timer.current), []);

  const closeOverlayAndClearTimer = useCallback(() => {
    clearTimer();
    clearTimeout(disconnectTimer.current);
    closeOverlay();
  }, [clearTimer, closeOverlay]);

  /** 网络抖动导致的临时断开延迟关闭，期间若重连成功（onConnected）则取消 */
  const handleDisconnected = useCallback(() => {
    clearTimeout(disconnectTimer.current);
    disconnectTimer.current = setTimeout(() => {
      closeOverlayAndClearTimer();
      setIsConnected(false);
      setConnect(false);
    }, 3000);
  }, [closeOverlayAndClearTimer]);

  const sendCustomSignal = useCallback(
    async (recvID: string | string[], customType: CustomType) => {
      const recvIDList = Array.isArray(recvID) ? recvID : [recvID];
      const data = {
        customType,
        data: {
          ...invitation,
        },
      };
      for (const userID of recvIDList) {
        if (!userID) continue;
        const { data: message } = await IMSDK.createCustomMessage({
          data: JSON.stringify(data),
          extension: "",
          description: "",
        });
        await IMSDK.sendMessage({
          recvID: userID,
          message,
          groupID: "",
          isOnlineOnly: true,
        });
      }
    },
    [invitation],
  );

  const checkTimeout = useCallback(() => {
    clearTimer();
    timer.current = setTimeout(() => {
      clearTimer();
      if (!signalRecvIDs.length) return;
      void sendCustomSignal(signalRecvIDs, CustomType.CallingCancel);
      // flutter onTimeoutCancelled：主叫侧写 timeout 记录，被叫收到 203 写 beCanceled
      void writeCallRecordBySession("timeout");
      closeOverlay();
    }, (invitation?.timeout ?? 30) * 1000);
  }, [
    clearTimer,
    closeOverlay,
    invitation,
    sendCustomSignal,
    signalRecvIDs,
    writeCallRecordBySession,
  ]);

  const tryInvite = useCallback(async () => {
    if (!isRecv && signalRecvIDs.length) {
      try {
        await sendCustomSignal(signalRecvIDs, CustomType.CallingInvite);
        checkTimeout();
      } catch (error) {
        feedbackToast({ msg: t("toast.inviteUserFailed"), error });
        closeOverlay();
      }
    }
  }, [checkTimeout, closeOverlay, isRecv, sendCustomSignal, signalRecvIDs]);

  useEffect(() => {
    if (!isOverlayOpen) return;
    void tryInvite();
  }, [isOverlayOpen, tryInvite]);

  const connectRtc = useCallback(
    (data?: AuthData) => {
      if (data) {
        setAuthData(data);
      }
      clearTimer();
      setTimeout(() => setConnect(true));
    },
    [clearTimer],
  );

  return (
    <DraggableModalWrap
      title={null}
      footer={null}
      open={isOverlayOpen}
      closable={false}
      maskClosable={false}
      keyboard={false}
      mask={false}
      centered
      width="auto"
      onCancel={closeOverlayAndClearTimer}
      destroyOnClose
      ignoreClasses=".ignore-drag, .no-padding-modal, .cursor-pointer"
      className="no-padding-modal rtc-single-modal"
      wrapClassName="pointer-events-none"
    >
      <div>
        {isOverlayOpen && (
          <LiveKitRoom
            serverUrl={authData.serverUrl}
            token={authData.token}
            video={invitation?.mediaType === "video"}
            audio={true}
            connect={connect}
            options={{
              publishDefaults: {
                videoCodec: "vp9",
                backupCodec: { codec: "vp8" },
              },
            }}
            onConnected={() => {
              clearTimeout(disconnectTimer.current);
              setIsConnected(true);
            }}
            onDisconnected={handleDisconnected}
          >
            <RtcLayout
              connect={connect}
              isConnected={isConnected}
              isRecv={isRecv}
              inviteData={inviteData}
              sendCustomSignal={sendCustomSignal}
              connectRtc={connectRtc}
              closeOverlay={closeOverlayAndClearTimer}
            />
          </LiveKitRoom>
        )}
      </div>
    </DraggableModalWrap>
  );
};

export default forwardRef(RtcCallModal);
