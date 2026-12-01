import { CloseOutlined, RightOutlined, SearchOutlined } from "@ant-design/icons";
import { Button, Checkbox, Input, Modal } from "antd";
import clsx from "clsx";
import { t } from "i18next";
import { useMemo, useState } from "react";

import friendIcon from "@/assets/images/chooseModal/friend.png";
import OIMAvatar from "@/components/OIMAvatar";
import { useContactStore } from "@/store";

export interface ShareCardFriend {
  userID: string;
  nickname: string;
  faceURL: string;
}

interface ShareCardModalProps {
  open: boolean;
  onCancel: () => void;
  onConfirm: (friends: ShareCardFriend[]) => Promise<void>;
}

const ShareCardModal = ({ open, onCancel, onConfirm }: ShareCardModalProps) => {
  const friendList = useContactStore((state) => state.friendList);
  const [keyword, setKeyword] = useState("");
  const [selectedIds, setSelectedIds] = useState<string[]>([]);
  const [expanded, setExpanded] = useState(true);
  const [loading, setLoading] = useState(false);

  const filtered = useMemo(() => {
    const search = keyword.trim().toLowerCase();
    if (!search) return friendList;
    return friendList.filter((friend) =>
      [friend.userID, friend.nickname, friend.remark].some((value) =>
        (value ?? "").toLowerCase().includes(search),
      ),
    );
  }, [friendList, keyword]);

  const selected = useMemo(
    () =>
      friendList
        .filter((friend) => selectedIds.includes(friend.userID))
        .map((friend) => ({
          userID: friend.userID,
          nickname: friend.nickname ?? friend.remark ?? friend.userID,
          faceURL: friend.faceURL ?? "",
        })),
    [friendList, selectedIds],
  );

  const toggle = (userID: string) => {
    setSelectedIds((previous) =>
      previous.includes(userID)
        ? previous.filter((id) => id !== userID)
        : [...previous, userID],
    );
  };

  const resetState = () => {
    setKeyword("");
    setSelectedIds([]);
    setExpanded(true);
  };

  const handleConfirm = async () => {
    if (!selected.length) return;
    setLoading(true);
    try {
      await onConfirm(selected);
      resetState();
    } finally {
      setLoading(false);
    }
  };

  return (
    <Modal
      title={null}
      footer={null}
      centered
      open={open}
      closable={false}
      width={680}
      onCancel={onCancel}
      destroyOnClose
      afterClose={resetState}
      styles={{ mask: { opacity: 0, transition: "none" } }}
      className="no-padding-modal max-w-[80vw]"
      maskTransitionName=""
    >
      <div className="flex h-16 items-center justify-between bg-[var(--gap-text)] px-7">
        <div>{t("placeholder.share")}</div>
        <CloseOutlined
          className="cursor-pointer text-[var(--sub-text)]"
          rev={undefined}
          onClick={onCancel}
        />
      </div>

      <div className="mx-9 mt-5 flex h-[460px] rounded-md border border-[var(--gap-text)]">
        <div className="flex flex-1 flex-col border-r border-[var(--gap-text)]">
          <div className="p-3">
            <Input
              allowClear
              prefix={<SearchOutlined />}
              placeholder={t("placeholder.search")}
              value={keyword}
              onChange={(event) => setKeyword(event.target.value)}
            />
          </div>
          <div
            className="mx-2 flex cursor-pointer items-center gap-2 rounded-md px-3 py-2.5 hover:bg-[var(--primary-active)]"
            onClick={() => setExpanded((value) => !value)}
          >
            <img src={friendIcon} width={20} alt="friend" />
            <span className="flex-1">{t("placeholder.myFriend")}</span>
            <RightOutlined
              rev={undefined}
              className={clsx("text-xs text-[var(--sub-text)] transition-transform", {
                "rotate-90": expanded,
              })}
            />
          </div>
          {expanded && (
            <div className="mt-1 flex-1 overflow-y-auto pb-3">
              {filtered.map((friend) => {
                const name = friend.nickname ?? friend.remark ?? friend.userID;
                return (
                  <div
                    key={friend.userID}
                    className="mx-2 flex cursor-pointer items-center rounded-md px-3 py-2 hover:bg-[var(--primary-active)]"
                    onClick={() => toggle(friend.userID)}
                  >
                    <Checkbox checked={selectedIds.includes(friend.userID)} />
                    <div className="ml-3">
                      <OIMAvatar size={28} src={friend.faceURL} text={name} />
                    </div>
                    <span className="ml-3 max-w-[130px] truncate text-sm">{name}</span>
                  </div>
                );
              })}
              {!filtered.length && (
                <div className="py-10 text-center text-xs text-[var(--sub-text)]">
                  {t("empty.noSearchResults")}
                </div>
              )}
            </div>
          )}
        </div>

        <div className="flex flex-1 flex-col overflow-hidden">
          <div className="mx-5 py-5.5">
            {t("placeholder.selected")}
            <span className="text-[var(--primary)]">{` ${selected.length} `}</span>
          </div>
          <div className="mb-3 flex-1 overflow-y-auto">
            {selected.map((friend) => (
              <div
                key={friend.userID}
                className="mx-2 flex items-center justify-between rounded-md px-3.5 py-2.5"
              >
                <div className="flex items-center">
                  <OIMAvatar src={friend.faceURL} text={friend.nickname} />
                  <span className="ml-3 max-w-[120px] truncate">{friend.nickname}</span>
                </div>
                <CloseOutlined
                  rev={undefined}
                  className="cursor-pointer text-[var(--sub-text)]"
                  onClick={() => toggle(friend.userID)}
                />
              </div>
            ))}
          </div>
        </div>
      </div>

      <div className="flex justify-end px-9 py-6">
        <Button
          className="mr-6 border-0 bg-[var(--chat-bubble)] px-6"
          onClick={onCancel}
        >
          {t("cancel")}
        </Button>
        <Button
          className="px-6"
          type="primary"
          loading={loading}
          onClick={() => void handleConfirm()}
        >
          {t("confirm")}
        </Button>
      </div>
    </Modal>
  );
};

export default ShareCardModal;
