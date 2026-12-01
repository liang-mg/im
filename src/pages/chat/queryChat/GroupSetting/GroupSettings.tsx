import { CheckOutlined, RightOutlined } from "@ant-design/icons";
import { AllowType, GroupVerificationType } from "@openim/wasm-client-sdk";
import { Button, Divider, Dropdown, Upload, UploadProps } from "antd";
import clsx from "clsx";
import { t } from "i18next";
import { memo, useCallback } from "react";
import { useCopyToClipboard } from "react-use";

import copy from "@/assets/images/chatSetting/copy.png";
import edit_avatar from "@/assets/images/chatSetting/edit_avatar.png";
import EditableContent from "@/components/EditableContent";
import OIMAvatar from "@/components/OIMAvatar";
import SettingRow from "@/components/SettingRow";
import { useCurrentMemberRole } from "@/hooks/useCurrentMemberRole";
import { feedbackToast } from "@/utils/common";
import { emit } from "@/utils/events";
import { uploadFile } from "@/utils/imCommon";

import GroupMemberRow from "./GroupMemberRow";
import { type PermissionField, useGroupSettings } from "./useGroupSettings";

const DIVIDER = <Divider className="m-0 border-4 border-[#F4F5F7]" />;

const GroupSettings = ({
  updateTravel,
  closeOverlay,
}: {
  updateTravel: () => void;
  closeOverlay: () => void;
}) => {
  const { isNomal, isOwner, isAdmin, isJoinGroup } = useCurrentMemberRole();

  const {
    currentGroupInfo,
    myGroupNickname,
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
    isAllMuted,
    tryQuitGroup,
    tryDismissGroup,
  } = useGroupSettings({ closeOverlay });

  const [, copyToClipboard] = useCopyToClipboard();

  const customUpload: NonNullable<UploadProps["customRequest"]> = (options) => {
    if (!(options.file instanceof File)) return;
    const file = options.file;
    void (async () => {
      try {
        const {
          data: { url },
        } = await uploadFile(file);
        await updateGroupInfo({ faceURL: url });
        options.onSuccess?.({ url });
      } catch (error) {
        feedbackToast({ error: t("toast.updateAvatarFailed") });
        options.onError?.(error instanceof Error ? error : new Error(String(error)));
      }
    })();
  };

  const updateGroupName = useCallback(
    async (groupName: string) => {
      await updateGroupInfo({ groupName });
    },
    [updateGroupInfo],
  );

  const transferGroup = () => {
    emit("OPEN_CHOOSE_MODAL", {
      type: "TRANSFER_IN_GROUP",
      extraData: currentGroupInfo?.groupID,
    });
  };

  const hasPermissions = isAdmin || isOwner;

  const currentVerification =
    currentGroupInfo?.needVerification ?? GroupVerificationType.ApplyNeedInviteNot;
  const verificationItems = [
    {
      key: GroupVerificationType.ApplyNeedInviteNot,
      label: t("placeholder.verificationInviteNoNeed"),
    },
    {
      key: GroupVerificationType.AllNeed,
      label: t("placeholder.verificationNeedMessage"),
    },
    {
      key: GroupVerificationType.AllNot,
      label: t("placeholder.verificationAllowAll"),
    },
  ];
  const verificationLabel =
    verificationItems.find((item) => item.key === currentVerification)?.label ??
    verificationItems[0].label;

  const lookMemberNotAllowed =
    currentGroupInfo?.lookMemberInfo === AllowType.NotAllowed;
  const addFriendNotAllowed =
    currentGroupInfo?.applyMemberFriend === AllowType.NotAllowed;

  return (
    <div className="flex h-full flex-col">
      <div className="flex items-center p-4">
        <div className="flex items-center">
          <Upload
            accept="image/*"
            className={clsx({ "disabled-upload": isNomal })}
            openFileDialogOnClick={hasPermissions}
            showUploadList={false}
            customRequest={customUpload}
          >
            <div className="relative">
              <OIMAvatar
                isgroup
                src={currentGroupInfo?.faceURL}
                text={currentGroupInfo?.groupName}
              />
              {hasPermissions && (
                <img
                  className="absolute -bottom-1 -right-1"
                  width={15}
                  src={edit_avatar}
                  alt="edit avatar"
                />
              )}
            </div>
          </Upload>

          <EditableContent
            textClassName="font-medium"
            value={currentGroupInfo?.groupName}
            editable={hasPermissions}
            onChange={updateGroupName}
          />
        </div>
      </div>

      {DIVIDER}
      {currentGroupInfo && isJoinGroup && (
        <GroupMemberRow
          currentGroupInfo={currentGroupInfo}
          isNomal={isNomal}
          updateTravel={updateTravel}
        />
      )}
      {DIVIDER}
      {DIVIDER}

      <SettingRow className="pb-2" title={`${t("placeholder.group")}ID`}>
        <div className="flex items-center">
          <span className="mr-1 text-xs text-[var(--sub-text)]">
            {currentGroupInfo?.groupID}
          </span>
          <img
            className="cursor-pointer"
            width={14}
            src={copy}
            alt=""
            onClick={() => {
              copyToClipboard(currentGroupInfo?.groupID ?? "");
              feedbackToast({ msg: t("toast.copySuccess") });
            }}
          />
        </div>
      </SettingRow>
      <SettingRow title={t("placeholder.groupTppe")}>
        <span className="text-xs text-[var(--sub-text)]">
          {t("placeholder.workGroup")}
        </span>
      </SettingRow>
      <SettingRow title={t("placeholder.myGroupNickname")}>
        <EditableContent
          className="!ml-0"
          textClassName="text-xs text-[var(--sub-text)]"
          value={myGroupNickname}
          placeholder={t("placeholder.pleaseEnter")}
          editable={isJoinGroup}
          onChange={updateMyNickname}
        />
      </SettingRow>

      {DIVIDER}

      <SettingRow title={t("placeholder.sticky")} value={isPinned} tryChange={tryPin} />
      <SettingRow
        title={t("placeholder.notNotify")}
        value={isNotNotify}
        tryChange={tryNotNotify}
      />
      <SettingRow
        title={t("placeholder.allMuted")}
        value={isAllMuted}
        tryChange={tryAllMute}
        hidden={!hasPermissions}
      />
      <SettingRow title={t("toast.clearChatHistory")} rowClick={tryClearHistory}>
        <RightOutlined rev={undefined} className="text-xs text-[var(--sub-text)]" />
      </SettingRow>

      {DIVIDER}

      {hasPermissions && (
        <>
          <Dropdown
            trigger={["click"]}
            placement="bottomRight"
            menu={{
              className: "group-setting-menu",
              selectedKeys: [String(currentVerification)],
              items: verificationItems.map((item) => ({
                key: String(item.key),
                label: (
                  <div className="flex items-center justify-between gap-8">
                    <span>{item.label}</span>
                    {item.key === currentVerification && (
                      <CheckOutlined className="text-[var(--primary)]" />
                    )}
                  </div>
                ),
              })),
              onClick: ({ key }) => {
                void updateVerification(Number(key) as GroupVerificationType);
              },
            }}
          >
            <div className="cursor-pointer">
              <SettingRow title={t("placeholder.groupVerification")}>
                <div className="flex items-center text-xs text-[var(--sub-text)]">
                  <span>{verificationLabel}</span>
                  <RightOutlined rev={undefined} className="ml-2 text-xs" />
                </div>
              </SettingRow>
            </div>
          </Dropdown>

          <Dropdown
            trigger={["click"]}
            placement="bottomRight"
            menu={{
              className: "group-setting-menu",
              items: [
                {
                  key: "lookMemberInfo",
                  label: lookMemberNotAllowed
                    ? t("placeholder.permissionLookAllow")
                    : t("placeholder.permissionLookNotAllow"),
                },
                {
                  key: "applyMemberFriend",
                  label: addFriendNotAllowed
                    ? t("placeholder.permissionFriendAllow")
                    : t("placeholder.permissionFriendNotAllow"),
                },
              ],
              onClick: ({ key }) => {
                const field = key as PermissionField;
                const currentValue =
                  field === "lookMemberInfo"
                    ? currentGroupInfo?.lookMemberInfo
                    : currentGroupInfo?.applyMemberFriend;
                const nextValue =
                  currentValue === AllowType.NotAllowed
                    ? AllowType.Allowed
                    : AllowType.NotAllowed;
                void updatePermission(field, nextValue);
              },
            }}
          >
            <div className="cursor-pointer">
              <SettingRow title={t("placeholder.groupMemberPermissions")}>
                <RightOutlined
                  rev={undefined}
                  className="text-xs text-[var(--sub-text)]"
                />
              </SettingRow>
            </div>
          </Dropdown>
        </>
      )}

      {DIVIDER}

      {isOwner && (
        <>
          <SettingRow
            className="cursor-pointer"
            title={t("placeholder.transferGroup")}
            rowClick={transferGroup}
          >
            <RightOutlined rev={undefined} />
          </SettingRow>
        </>
      )}

      <div className="flex-1" />
      {isJoinGroup && (
        <div className="flex w-full justify-center pb-3 pt-24">
          {!isOwner ? (
            <Button type="primary" danger ghost onClick={tryQuitGroup}>
              {t("placeholder.exitGroup")}
            </Button>
          ) : (
            <Button type="primary" danger onClick={tryDismissGroup}>
              {t("placeholder.disbandGroup")}
            </Button>
          )}
        </div>
      )}
    </div>
  );
};

export default memo(GroupSettings);
