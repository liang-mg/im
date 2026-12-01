import { MessageStatus, MessageType, SessionType } from "@openim/wasm-client-sdk";
import type { MessageItem } from "@openim/wasm-client-sdk/lib/types/entity";

import { CustomType } from "@/constants";
import { IMSDK } from "@/layout/MainContentWrap";

/**
 * 对齐 flutter 的 CallState：只有这几种状态会写进聊天记录。
 * 人称差异由 state 表达（cancel / beCanceled），不靠翻转消息方向。
 */
export type CallRecordState =
  | "hangup"
  | "beHangup"
  | "cancel"
  | "beCanceled"
  | "reject"
  | "beRejected"
  | "timeout";

export interface CallRecordInfo {
  mediaType: "audio" | "video";
  /** 通话秒数，与 flutter createCallMessage 的 duration 一致 */
  duration: number;
  state: CallRecordState;
}

export interface ParsedCallRecord extends CallRecordInfo {
  customType: number;
  /** 已经格式化好的 mm:ss，兼容旧数据里直接存字符串的情况 */
  durationText: string;
}

const CALL_RECORD_STATES: CallRecordState[] = [
  "hangup",
  "beHangup",
  "cancel",
  "beCanceled",
  "reject",
  "beRejected",
  "timeout",
];

/** 旧版 reason -> flutter state */
const LEGACY_REASON_MAP: Record<string, CallRecordState> = {
  connected: "hangup",
  cancel: "cancel",
  peerCancel: "beCanceled",
  reject: "reject",
  peerReject: "beRejected",
  timeout: "timeout",
};

const pad = (value: number) => String(value).padStart(2, "0");
const formatDuration = (seconds: number) =>
  `${pad(Math.floor(seconds / 60))}:${pad(seconds % 60)}`;

const parseState = (raw: unknown): CallRecordState | null => {
  if (typeof raw !== "string") return null;
  if (CALL_RECORD_STATES.includes(raw as CallRecordState)) {
    return raw as CallRecordState;
  }
  return LEGACY_REASON_MAP[raw] ?? null;
};

/**
 * 安全解析一条自定义消息里的通话记录。
 * 非通话记录、非法 JSON、未知 state 一律返回 null，绝不抛异常——
 * useGlobalEvents / RtcControl 会对所有 CustomMessage 做解析，
 * 任何异常都会中断整批新消息处理。
 */
export const parseCallRecord = (data?: string): ParsedCallRecord | null => {
  if (!data) return null;
  try {
    const parsed = JSON.parse(data) as Record<string, unknown>;
    const customType = parsed?.customType;
    if (
      customType !== CustomType.CallRecord &&
      customType !== CustomType.CallRecordLegacy
    ) {
      return null;
    }

    // flutter 结构：{ customType: 901, data: { duration, state, type } }
    const rawPayload = parsed.data;
    const payload =
      rawPayload && typeof rawPayload === "object" && !Array.isArray(rawPayload)
        ? (rawPayload as Record<string, unknown>)
        : parsed;

    const state = parseState(payload.state) ?? parseState(parsed.reason);
    if (!state) return null;

    const rawDuration = payload.duration;
    const duration =
      typeof rawDuration === "number" && Number.isFinite(rawDuration)
        ? Math.max(0, Math.floor(rawDuration))
        : 0;
    const durationText =
      typeof rawDuration === "string" ? rawDuration : formatDuration(duration);
    const mediaType =
      (payload.type ?? payload.mediaType) === "video" ? "video" : "audio";

    return {
      customType: customType as number,
      mediaType,
      duration,
      state,
      durationText,
    };
  } catch {
    return null;
  }
};

/** 判断消息是不是通话记录（用于接收侧的兜底放行） */
export const isCallRecordMessage = (message?: {
  contentType?: number;
  customElem?: { data?: string };
}): boolean => {
  if (message?.contentType !== MessageType.CustomMessage) return false;
  return parseCallRecord(message.customElem?.data) !== null;
};

export interface InsertCallRecordParams extends CallRecordInfo {
  inviterUserID: string;
  inviteeUserID: string;
}

export interface InsertGroupCallRecordParams extends CallRecordInfo {
  groupID: string;
  /** 群通话与单聊一致：sendID 固定为发起人，被叫端写记录时也用主叫 ID */
  inviterUserID: string;
}

/**
 * 创建一条通话记录消息。数据结构与 flutter createCallMessage 完全一致。
 * sessionType 显式指定：SDK Go 层才会在 checkID 时补全，不能依赖。
 */
export const createCallRecordMessage = async (
  info: CallRecordInfo,
  sessionType: SessionType = SessionType.Single,
) => {
  const { data: message } = await IMSDK.createCustomMessage({
    data: JSON.stringify({
      customType: CustomType.CallRecord,
      data: {
        duration: info.duration,
        state: info.state,
        type: info.mediaType,
      },
    }),
    extension: "",
    description: "",
  });
  message.sessionType = sessionType;
  return message;
};

/**
 * 按 flutter 模型写通话记录：
 * - 只插入本地会话，不 sendMessage；双方各自写一条
 * - 归属固定：sendID 永远是主叫、recvID 永远是被叫，绝不随查看者翻转
 * - 人称差异由 state（cancel / beCanceled ...）表达
 * - status=2、isRead=true，与 flutter 的 message..status=2..isRead=true 对齐
 */
export const insertCallRecord = async (
  params: InsertCallRecordParams,
): Promise<MessageItem | null> => {
  const { inviterUserID, inviteeUserID, state } = params;
  if (!inviterUserID || !inviteeUserID) {
    console.warn("[callRecord] 缺少 userID，跳过写入", { state });
    return null;
  }
  try {
    const message = await createCallRecordMessage(params);
    message.status = MessageStatus.Succeeded;
    message.isRead = true;

    const { data: inserted } = await IMSDK.insertSingleMessageToLocalStorage({
      message,
      recvID: inviteeUserID,
      sendID: inviterUserID,
    });
    console.log("[callRecord] 本地写入成功", {
      state,
      inviterUserID,
      inviteeUserID,
      duration: params.duration,
    });
    return inserted ?? message;
  } catch (error) {
    console.error("[callRecord] 本地写入失败", error);
    return null;
  }
};

/**
 * 群通话记录：与单聊记录归属规则一致。
 * - 写进群会话（insertGroupMessageToLocalStorage），不 sendMessage
 * - sendID 固定为发起人 inviterUserID，被叫端写记录时也归到主叫名下
 * - status=2、isRead=true，与 flutter 对齐
 * - 人称差异由 state（cancel/beCanceled、hangup/beHangup）表达
 */
export const insertGroupCallRecord = async (
  params: InsertGroupCallRecordParams,
): Promise<MessageItem | null> => {
  const { groupID, inviterUserID, state } = params;
  if (!groupID || !inviterUserID) {
    console.warn("[callRecord] 群记录缺少 groupID/inviterUserID，跳过写入", {
      state,
    });
    return null;
  }
  try {
    const message = await createCallRecordMessage(params, SessionType.Group);
    message.status = MessageStatus.Succeeded;
    message.isRead = true;

    const { data: inserted } = await IMSDK.insertGroupMessageToLocalStorage({
      message,
      groupID,
      sendID: inviterUserID,
    });
    console.log("[callRecord] 群记录本地写入成功", {
      state,
      groupID,
      inviterUserID,
      duration: params.duration,
    });
    return inserted ?? message;
  } catch (error) {
    console.error("[callRecord] 群记录本地写入失败", error);
    return null;
  }
};
