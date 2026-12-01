import { RightOutlined } from "@ant-design/icons";
import { MessageReceiveOption, SetConversationParams } from "@openim/wasm-client-sdk";
import { Button, Divider, Drawer } from "antd";
import clsx from "clsx";
import { t } from "i18next";
import { forwardRef, ForwardRefRenderFunction, memo, useEffect, useState } from "react";

import { modal } from "@/AntdGlobalComp";
import OIMAvatar from "@/components/OIMAvatar";
import SettingRow from "@/components/SettingRow";
import { OverlayVisibleHandle, useOverlayVisible } from "@/hooks/useOverlayVisible";
import { IMSDK } from "@/layout/MainContentWrap";
import { useConversationStore } from "@/store";
import { useContactStore } from "@/store/contact";
import { feedbackToast } from "@/utils/common";
import { emit } from "@/utils/events";

import BurnTimeModal, { BURN_TIME_OPTIONS, formatBurnTime } from "./BurnTimeModal";

const DIVIDER = <Divider className="m-0 border-4 border-[#F4F5F7]" />;

const SingleSetting: ForwardRefRenderFunction<OverlayVisibleHandle, unknown> = (
  _,
  ref,
) => {
  const currentConversation = useConversationStore(
    (state) => state.currentConversation,
  );

  const isBlack = useContactStore((state) => state.blackList).some(
    (black) => currentConversation?.userID === black.userID,
  );
  const isFriend = useContactStore((state) => state.friendList).some(
    (friend) => currentConversation?.userID === friend.userID,
  );

  const { isOverlayOpen, closeOverlay } = useOverlayVisible(ref);

  const [isPinned, setIsPinned] = useState(false);
  const [isNotNotify, setIsNotNotify] = useState(false);
  const [isMsgDestruct, setIsMsgDestruct] = useState(false);
  const [burnTime, setBurnTime] = useState(0);
  const [burnModalOpen, setBurnModalOpen] = useState(false);

  useEffect(() => {
    if (!currentConversation) return;
    setIsPinned(Boolean(currentConversation.isPinned));
    setIsNotNotify(currentConversation.recvMsgOpt === 2);
    setIsMsgDestruct(Boolean(currentConversation.isMsgDestruct));
    setBurnTime(currentConversation.msgDestructTime ?? 0);
  }, [currentConversation]);

  /** 改完会话配置后，把最新的会话写回 store（列表排序、免打扰状态都会跟着变） */
  const refreshConversation = async () => {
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
  };

  const updateConversation = async (
    params: Omit<SetConversationParams, "conversationID">,
    failMsg: string,
  ) => {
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
  };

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

  const tryDestruct = async (checked: boolean) => {
    const nextTime = checked ? burnTime || BURN_TIME_OPTIONS[0].value : burnTime;
    setIsMsgDestruct(checked);
    if (checked && !burnTime) setBurnTime(nextTime);
    await updateConversation(
      { isMsgDestruct: checked, msgDestructTime: nextTime },
      t("toast.updateConversationPrivateStateFailed"),
    );
  };

  const saveBurnTime = async (seconds: number) => {
    setBurnTime(seconds);
    await updateConversation(
      { isMsgDestruct: true, msgDestructTime: seconds },
      t("toast.updateConversationPrivateStateFailed"),
    );
    setIsMsgDestruct(true);
    setBurnModalOpen(false);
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
          feedbackToast({ error, msg: t("toast.clearConversationMessagesFailed") });
        }
      },
    });
  };

  const updateBlack = async () => {
    if (!currentConversation) return;
    const execFunc = async () => {
      try {
        isBlack
          ? await IMSDK.removeBlack(currentConversation?.userID)
          : await IMSDK.addBlack({
              toUserID: currentConversation?.userID,
            });
      } catch (error) {
        feedbackToast({ error, msg: t("toast.updateBlackStateFailed") });
      }
    };
    if (!isBlack) {
      modal.confirm({
        title: t("placeholder.moveBlacklist"),
        content: (
          <div className="flex items-baseline">
            <div>{t("toast.confirmMoveBlacklist")}</div>
            <span className="text-xs text-[var(--sub-text)]">
              {t("placeholder.willFilterThisUserMessage")}
            </span>
          </div>
        ),
        onOk: execFunc,
      });
    } else {
      await execFunc();
    }
  };

  const tryUnfriend = () => {
    if (!currentConversation) return;
    modal.confirm({
      title: t("placeholder.unfriend"),
      content: t("toast.confirmUnfriend"),
      onOk: async () => {
        try {
          await IMSDK.deleteFriend(currentConversation.userID);
        } catch (error) {
          feedbackToast({ error, msg: t("toast.unfriendFailed") });
        }
      },
    });
  };

  const openUserCard = () => {
    emit("OPEN_USER_CARD", { userID: currentConversation?.userID });
  };

  return (
    <Drawer
      title={t("placeholder.setting")}
      placement="right"
      rootClassName="chat-drawer"
      destroyOnClose
      onClose={closeOverlay}
      open={isOverlayOpen}
      maskClassName="opacity-0"
      maskMotion={{
        visible: false,
      }}
      width={450}
      getContainer={"#chat-container"}
    >
      <div
        className="flex cursor-pointer items-center justify-between p-4"
        onClick={openUserCard}
      >
        <div className="flex items-center">
          <OIMAvatar
            src={currentConversation?.faceURL}
            text={currentConversation?.showName}
          />
          <div className="ml-3">{currentConversation?.showName}</div>
        </div>
        <RightOutlined rev={undefined} />
      </div>
      {DIVIDER}

      <SettingRow title={t("placeholder.sticky")} value={isPinned} tryChange={tryPin} />
      <SettingRow
        title={t("placeholder.notNotify")}
        value={isNotNotify}
        tryChange={tryNotNotify}
      />
      <SettingRow
        title={t("placeholder.moveBlacklist")}
        value={isBlack}
        tryChange={updateBlack}
      />
      {DIVIDER}

      <SettingRow
        title={t("placeholder.privateChat")}
        value={isMsgDestruct}
        tryChange={tryDestruct}
      />
      <SettingRow
        title={t("placeholder.privateChatTime")}
        rowClick={() => setBurnModalOpen(true)}
      >
        <div
          className={clsx(
            "flex cursor-pointer items-center",
            isMsgDestruct ? "text-[var(--text)]" : "text-[var(--sub-text)]",
          )}
        >
          <span>{formatBurnTime(burnTime)}</span>
          <RightOutlined rev={undefined} className="ml-2 text-xs" />
        </div>
      </SettingRow>
      {DIVIDER}

      <SettingRow title={t("toast.clearChatHistory")} rowClick={tryClearHistory}>
        <RightOutlined rev={undefined} className="text-xs text-[var(--sub-text)]" />
      </SettingRow>

      <div className="flex-1" />
      {isFriend && (
        <div className="flex w-full justify-center pb-3 pt-24">
          <Button type="primary" danger onClick={tryUnfriend}>
            {t("placeholder.unfriend")}
          </Button>
        </div>
      )}

      <BurnTimeModal
        open={burnModalOpen}
        value={burnTime}
        onCancel={() => setBurnModalOpen(false)}
        onSave={saveBurnTime}
      />
    </Drawer>
  );
};

export default memo(forwardRef(SingleSetting));
