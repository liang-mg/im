import {
  RoomAudioRenderer,
  TrackLoop,
  TrackRefContext,
  useConnectionState,
  useParticipants,
  useRemoteParticipants,
  useTracks,
  VideoTrack,
} from "@livekit/components-react";
import { SessionType } from "@openim/wasm-client-sdk";
import { PublicUserItem } from "@openim/wasm-client-sdk/lib/types/entity";
import { Spin } from "antd";
import clsx from "clsx";
import {
  ConnectionState,
  LocalParticipant,
  Participant,
  ParticipantEvent,
  Track,
} from "livekit-client";
import { useEffect, useMemo, useState } from "react";

import OIMAvatar from "@/components/OIMAvatar";
import { CustomType } from "@/constants";
import { useUserStore } from "@/store";

import { AuthData, InviteData } from "./data";
import { RtcControl } from "./RtcControl";

const localVideoClasses =
  "absolute right-3 top-3 !w-[100px] !h-[150px] rounded-md z-10";
const remoteVideoClasses = "absolute top-0 z-0";

interface IRtcLayoutProps {
  connect: boolean;
  isConnected: boolean;
  isRecv: boolean;
  inviteData?: InviteData;
  closeOverlay: () => void;
  sendCustomSignal: (
    recvID: string | string[],
    customType: CustomType,
  ) => Promise<void>;
  connectRtc: (data?: AuthData) => void;
}
export const RtcLayout = ({
  connect,
  isConnected,
  isRecv,
  inviteData,
  connectRtc,
  sendCustomSignal,
  closeOverlay,
}: IRtcLayoutProps) => {
  const isVideoCall = inviteData?.invitation?.mediaType === "video";
  const tracks = useTracks([Track.Source.Camera]);
  const remoteParticipant = tracks.find((track) => !isLocal(track.participant));
  const remoteParticipantInstance = remoteParticipant?.participant;
  const isWaiting = !connect && !isConnected;
  // 只有对方真正进入房间才算接通；仅本地 connect 成功不代表有人接听
  const hasRemoteParticipant = useRemoteParticipants().length > 0;
  const [isRemoteVideoMuted, setIsRemoteVideoMuted] = useState(false);
  /** 扬声器（远端音频）开关 */
  const [speakerMuted, setSpeakerMuted] = useState(false);

  const connectState = useConnectionState();

  useEffect(() => {
    if (!remoteParticipantInstance?.identity) return;
    const trackMuteUpdate = () => {
      setIsRemoteVideoMuted(!remoteParticipantInstance.isCameraEnabled);
    };
    remoteParticipantInstance.on(ParticipantEvent.TrackMuted, trackMuteUpdate);
    remoteParticipantInstance.on(ParticipantEvent.TrackUnmuted, trackMuteUpdate);
    trackMuteUpdate();
    return () => {
      remoteParticipantInstance.off(ParticipantEvent.TrackMuted, trackMuteUpdate);
      remoteParticipantInstance.off(ParticipantEvent.TrackUnmuted, trackMuteUpdate);
    };
  }, [remoteParticipantInstance]);

  const isGroupCall =
    inviteData?.invitation?.sessionType === SessionType.Group &&
    Boolean(inviteData?.invitation?.groupID);
  /** 群视频：接通后用大窗口 + 头像网格，点头像切换主画面 */
  const isGroupVideo = isGroupCall && isVideoCall;

  const renderContent = () => {
    if (!isWaiting && isVideoCall && !isRemoteVideoMuted) return null;

    if (isGroupCall) {
      return (
        <GroupProfile
          groupName={inviteData?.groupInfo?.groupName}
          faceURL={inviteData?.groupInfo?.faceURL}
          participants={inviteData?.participants ?? []}
        />
      );
    }

    return (
      <SingleProfile
        isWaiting={isWaiting}
        userInfo={inviteData?.participant?.userInfo}
      />
    );
  };

  return (
    <Spin spinning={connectState === ConnectionState.Connecting}>
      <div
        className="relative"
        style={{
          height: `${isGroupVideo ? 560 : 340}px`,
          width: `${isGroupVideo ? 900 : 480}px`,
        }}
      >
        <div
          className={clsx(
            "flex h-full flex-col items-center justify-between bg-[#262729]",
            { "!bg-[#F2F8FF]": isWaiting },
          )}
        >
          {isGroupVideo && isConnected ? (
            <GroupVideoStage
              tracks={tracks}
              participants={inviteData?.participants ?? []}
            />
          ) : (
            renderContent()
          )}
          {inviteData?.invitation && (
            <RtcControl
              isWaiting={isWaiting}
              isRecv={isRecv}
              isConnected={isConnected}
              hasRemoteParticipant={hasRemoteParticipant}
              invitation={inviteData.invitation}
              closeOverlay={closeOverlay}
              connectRtc={connectRtc}
              sendCustomSignal={sendCustomSignal}
              speakerMuted={speakerMuted}
              onToggleSpeaker={() => setSpeakerMuted((v) => !v)}
            />
          )}
        </div>
        {!isGroupVideo && isConnected && (
          <TrackLoop tracks={tracks}>
            <TrackRefContext.Consumer>
              {(track) =>
                track && (
                  <VideoTrack
                    {...track}
                    className={
                      isLocal(track.participant)
                        ? localVideoClasses
                        : `${remoteVideoClasses} ${isRemoteVideoMuted ? "hidden" : ""}`
                    }
                  />
                )
              }
            </TrackRefContext.Consumer>
          </TrackLoop>
        )}
      </div>
      <RoomAudioRenderer muted={speakerMuted} />
    </Spin>
  );
};

/** 群视频主画面：头像网格 + 点选放大 + 有视频轨则显示视频 */
interface StageUser {
  userID: string;
  nickname: string;
  faceURL?: string;
  /** 只存真正有视频轨的引用（占位轨 publication 为 undefined，不能传给 VideoTrack） */
  cameraTrack?: {
    participant: Participant;
    publication: NonNullable<ReturnType<typeof useTracks>[number]["publication"]>;
    source: Track.Source;
  };
  isCameraOn: boolean;
}
const GroupVideoStage = ({
  tracks,
  participants,
}: {
  tracks: ReturnType<typeof useTracks>;
  participants: PublicUserItem[];
}) => {
  const allParticipants = useParticipants();
  const selfID = useUserStore((state) => state.selfInfo.userID);
  const [mainUserID, setMainUserID] = useState<string>("");

  // LiveKit 参与者（identity=用户ID）+ 通讯录头像昵称 + 摄像头轨道
  const users = useMemo<StageUser[]>(() => {
    return allParticipants.map((p) => {
      const info = participants.find((u) => u.userID === p.identity);
      const found = tracks.find(
        (t) =>
          t.participant.identity === p.identity && t.source === Track.Source.Camera,
      );
      // 收窄掉占位轨（publication 为空），否则传给 VideoTrack 会报 No TrackRef
      const cameraTrack = found?.publication
        ? {
            participant: found.participant,
            publication: found.publication,
            source: found.source,
          }
        : undefined;
      return {
        userID: p.identity,
        nickname: info?.nickname || p.name || p.identity,
        faceURL: info?.faceURL,
        cameraTrack,
        isCameraOn: Boolean(cameraTrack) && p.isCameraEnabled,
      };
    });
  }, [allParticipants, participants, tracks]);

  // 默认主画面：优先第一个开摄像头的远端，否则第一个人
  useEffect(() => {
    if (mainUserID && users.some((u) => u.userID === mainUserID)) return;
    const first = users.find((u) => u.userID !== selfID && u.isCameraOn) ?? users[0];
    if (first) setMainUserID(first.userID);
  }, [users, mainUserID, selfID]);

  const mainUser = users.find((u) => u.userID === mainUserID) ?? users[0];

  return (
    <div className="absolute inset-0 flex flex-col">
      {/* 主画面 */}
      <div className="relative flex flex-1 items-center justify-center overflow-hidden bg-black">
        {mainUser?.isCameraOn && mainUser.cameraTrack ? (
          <VideoTrack
            trackRef={mainUser.cameraTrack}
            className="h-full w-full object-contain"
          />
        ) : (
          <div className="flex flex-col items-center gap-3">
            <OIMAvatar
              size={96}
              src={mainUser?.faceURL}
              text={mainUser?.nickname ?? ""}
            />
            <span className="text-sm text-white">{mainUser?.nickname ?? ""}</span>
          </div>
        )}
        {mainUser?.userID === selfID && (
          <span className="absolute left-3 top-3 rounded bg-black/40 px-2 py-1 text-xs text-white">
            {mainUser.nickname}（我）
          </span>
        )}
      </div>
      {/* 小窗成员条：点谁谁成主画面 */}
      <div className="flex shrink-0 items-center gap-3 overflow-x-auto bg-[#1e1f22] px-3 py-3">
        {users.map((user) => (
          <div
            key={user.userID}
            className={clsx(
              "relative h-[84px] w-[112px] shrink-0 cursor-pointer overflow-hidden rounded-md border-2",
              user.userID === mainUser?.userID
                ? "border-[var(--primary)]"
                : "border-transparent",
            )}
            onClick={() => setMainUserID(user.userID)}
          >
            {user.isCameraOn && user.cameraTrack ? (
              <VideoTrack
                trackRef={user.cameraTrack}
                className="h-full w-full object-cover"
              />
            ) : (
              <div className="flex h-full w-full flex-col items-center justify-center gap-1 bg-[#2b3038]">
                <OIMAvatar size={36} src={user.faceURL} text={user.nickname} />
                <span className="max-w-[100px] truncate text-xs text-white">
                  {user.nickname}
                  {user.userID === selfID ? "（我）" : ""}
                </span>
              </div>
            )}
          </div>
        ))}
      </div>
    </div>
  );
};

interface ISingleProfileProps {
  isWaiting: boolean;
  userInfo?: PublicUserItem;
}
const SingleProfile = ({ isWaiting, userInfo }: ISingleProfileProps) => {
  return (
    <div className="absolute top-[10%] flex flex-col items-center">
      <OIMAvatar size={48} src={userInfo?.faceURL} text={userInfo?.nickname} />
      <div
        className={clsx("mt-3 max-w-[120px] truncate text-white", {
          "!text-[var(--base-black)]": isWaiting,
        })}
      >
        {userInfo?.nickname}
      </div>
    </div>
  );
};

interface IGroupProfileProps {
  groupName?: string;
  faceURL?: string;
  participants: PublicUserItem[];
}
const GroupProfile = ({ groupName, faceURL, participants }: IGroupProfileProps) => {
  return (
    <div className="absolute inset-x-0 top-[8%] flex flex-col items-center">
      <OIMAvatar size={48} src={faceURL} text={groupName} />
      <div className="mt-3 max-w-[240px] truncate text-[var(--base-black)]">
        {groupName}
      </div>
      {participants.length > 0 && (
        <div className="mt-4 flex max-w-[380px] flex-wrap justify-center gap-3">
          {participants.slice(0, 9).map((user) => (
            <div key={user.userID} className="flex w-12 flex-col items-center">
              <OIMAvatar size={36} src={user.faceURL} text={user.nickname} />
              <span className="mt-1 max-w-[48px] truncate text-xs text-[var(--sub-text)]">
                {user.nickname}
              </span>
            </div>
          ))}
        </div>
      )}
    </div>
  );
};

const isLocal = (p: Participant) => {
  return p instanceof LocalParticipant;
};
