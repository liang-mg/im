import { ExclamationCircleFilled } from "@ant-design/icons";
import {
  AllowType,
  GroupStatus,
  GroupVerificationType,
  MessageReceiveOption,
  SetConversationParams,
} from "@openim/wasm-client-sdk";
import { GroupItem } from "@openim/wasm-client-sdk/lib/types/entity";
import { t } from "i18next";
import { useCallback, useEffect, useRef, useState } from "react";

import { modal } from "@/AntdGlobalComp";
import { IMSDK } from "@/layout/MainContentWrap";
import { useConversationStore, useUserStore } from "@/store";
import { feedbackToast } from "@/utils/common";
import { emit } from "@/utils/events";

export type PermissionField = "applyMemberFriend" | "lookMemberInfo";

export function useGroupSettings({ closeOverlay }: { closeOverlay: () => void }) {
  const currentGroupInfo = useConversationStore((state) => state.currentGroupInfo);
  const currentConversation = useConversationStore(
    (state) => state.currentConversation,
  );
  const currentMemberInGroup = useConversationStore(
    (state) => state.currentMemberInGroup,
  );
  const selfID = useUserStore((state) => state.selfInfo.userID);
  const currentGroupID = currentGroupInfo?.groupID;

  const [isPinned, setIsPinned] = useState(false);
  const [isNotNotify, setIsNotNotify] = useState(false);

  useEffect(() => {
    if (!currentConversation) return;
    setIsPinned(Boolean(currentConversation.isPinned));
    setIsNotNotify(
      currentConversation.recvMsgOpt ===
        MessageReceiveOption.ReceiveWithoutNotification,
    );
  }, [currentConversation]);

  const modalRef = useRef<{
    destroy: () => void;
  } | null>(null);

  const refreshConversation = useCallback(async () => {
    if (!currentConversation) return;
    try {
      const { data } = await IMSDK.getOneConversation({
        sourceID:
          currentConversation.conversationType === 1
            ? currentConversation.userID
            : currentConversation.groupID,
        sessionType: currentConversation.conversationType,
      });
      useConversationStore.getState().updateConversationList([data], "push");
    } catch (error) {
      console.error(error);
    }
  }, [currentConversation]);

  const updateConversation = useCallback(
    async (params: Omit<SetConversationParams, "conversationID">, failMsg: string) => {
      if (!currentConversation) return;
      try {
        await IMSDK.setConversation({
          conversationID: currentConversation.conversationID,
          ...params,
        });
        await refreshConversation();
      } catch (error) {
        feedbackToast({ error, msg: failMsg });
        await refreshConversation();
      }
    },
    [currentConversation, refreshConversation],
  );

  const tryPin = async (checked: boolean) => {
    setIsPinned(checked);
    await updateConversation({ isPinned: checked }, t("toast.pinConversationFailed"));
  };

  const tryNotNotify = async (checked: boolean) => {
    setIsNotNotify(checked);
    await updateConversation(
      {
        recvMsgOpt: checked
          ? MessageReceiveOption.ReceiveWithoutNotification
          : MessageReceiveOption.Receive,
      },
      t("toast.setConversationRecvMessageOptFailed"),
    );
  };

  const tryClearHistory = () => {
    if (!currentConversation) return;
    modal.confirm({
      title: t("toast.clearChatHistory"),
      content: t("toast.confirmClearChatHistory"),
      okText: "确定",
      cancelText: "取消",
      onOk: async () => {
        try {
          await IMSDK.clearConversationAndDeleteAllMsg(
            currentConversation.conversationID,
          );
          emit("CLEAR_CHAT_HISTORY");
          await refreshConversation();
        } catch (error) {
          feedbackToast({
            error,
            msg: t("toast.clearConversationMessagesFailed"),
          });
        }
      },
    });
  };

  const updateGroupInfo = useCallback(
    async (value: Partial<GroupItem>) => {
      if (!currentGroupID) return;
      try {
        await IMSDK.setGroupInfo({
          ...value,
          groupID: currentGroupID,
        });
      } catch (error) {
        feedbackToast({ error, msg: t("toast.updateGroupInfoFailed") });
      }
    },
    [currentGroupID],
  );

  /** 改自己在群里的名片，不影响好友昵称 */
  const updateMyNickname = useCallback(
    async (nickname: string) => {
      if (!currentGroupID || !selfID || !nickname.trim()) return;
      try {
        await IMSDK.setGroupMemberInfo({
          groupID: currentGroupID,
          userID: selfID,
          nickname: nickname.trim(),
        });
        if (currentMemberInGroup) {
          useConversationStore.getState().setCurrentMemberInGroup({
            ...currentMemberInGroup,
            nickname: nickname.trim(),
          });
        }
      } catch (error) {
        feedbackToast({ error, msg: t("toast.updateGroupInfoFailed") });
      }
    },
    [currentGroupID, currentMemberInGroup, selfID],
  );

  const updateVerification = useCallback(
    async (needVerification: GroupVerificationType) => {
      await updateGroupInfo({ needVerification });
    },
    [updateGroupInfo],
  );

  const updatePermission = useCallback(
    async (field: PermissionField, value: AllowType) => {
      await updateGroupInfo({ [field]: value });
    },
    [updateGroupInfo],
  );

  /** 全体禁言：开启需二次确认，关闭直接生效；状态由 OnGroupInfoChanged 自动回写 */
  const tryAllMute = async (checked: boolean) => {
    if (!checked) {
      await updateGroupInfo({ status: GroupStatus.Normal });
      return;
    }
    modal.confirm({
      title: t("placeholder.allMuted"),
      icon: <ExclamationCircleFilled style={{ color: "#faad14" }} />,
      content: (
        <div className="flex items-baseline">
          <div>{t("toast.confirmAllMuted")}</div>
          <span className="text-xs text-[var(--sub-text)]">
            {t("placeholder.onlyManageCanSend")}
          </span>
        </div>
      ),
      okText: "确定",
      cancelText: "取消",
      onOk: async () => {
        await updateGroupInfo({ status: GroupStatus.Muted });
      },
    });
  };

  const tryDismissGroup = () => {
    if (!currentGroupInfo || modalRef.current) return;

    modalRef.current = modal.confirm({
      title: t("placeholder.disbandGroup"),
      content: (
        <div className="flex items-baseline">
          <div>{t("toast.confirmDisbandGroup")}</div>
          <span className="text-xs text-[var(--sub-text)]">
            {t("placeholder.disbandGroupToast")}
          </span>
        </div>
      ),
      onOk: async () => {
        try {
          await IMSDK.dismissGroup(currentGroupInfo.groupID);
          closeOverlay();
        } catch (error) {
          feedbackToast({ error });
        }
        modalRef.current = null;
      },
      onCancel: () => {
        modalRef.current = null;
      },
    });
  };

  const tryQuitGroup = () => {
    if (!currentGroupInfo || modalRef.current) return;

    modalRef.current = modal.confirm({
      title: t("placeholder.exitGroup"),
      content: (
        <div className="flex items-baseline">
          <div>{t("toast.confirmExitGroup")}</div>
          <span className="text-xs text-[var(--sub-text)]">
            {t("placeholder.exitGroupToast")}
          </span>
        </div>
      ),
      onOk: async () => {
        try {
          await IMSDK.quitGroup(currentGroupInfo.groupID);
          closeOverlay();
        } catch (error) {
          feedbackToast({ error });
        }
        modalRef.current = null;
      },
      onCancel: () => {
        modalRef.current = null;
      },
    });
  };

  return {
    currentGroupInfo,
    currentConversation,
    myGroupNickname: currentMemberInGroup?.nickname ?? "",
    updateGroupInfo,
    updateMyNickname,
    tryPin,
    tryNotNotify,
    tryClearHistory,
    updateVerification,
    updatePermission,
    tryAllMute,
    isPinned,
    isNotNotify,
    isAllMuted: currentGroupInfo?.status === GroupStatus.Muted,
    tryQuitGroup,
    tryDismissGroup,
  };
}
