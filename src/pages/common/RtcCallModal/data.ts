import {
  PublicUserItem,
  SignalingInvitation,
  SignalingParticipantInfo,
} from "@openim/wasm-client-sdk";

export interface InviteData {
  invitation?: SignalingInvitation;
  participant?: SignalingParticipantInfo;
  isJoin?: boolean;
  /** 群通话：群名与头像（单聊不用） */
  groupInfo?: { groupName: string; faceURL: string };
  /** 群通话：参会成员信息（含主叫与被叫，用于多人头像展示） */
  participants?: PublicUserItem[];
}

export interface AuthData {
  serverUrl: string;
  token: string;
}
