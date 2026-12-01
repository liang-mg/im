import { Input } from "antd";
import { useMemo, useState } from "react";

import OIMAvatar from "@/components/OIMAvatar";
import { useContactStore } from "@/store";

interface CardPanelProps {
  onSend: (friend: { userID: string; nickname: string; faceURL: string }) => void;
  closePop: () => void;
}

const CardPanel = ({ onSend, closePop }: CardPanelProps) => {
  const friendList = useContactStore((state) => state.friendList);
  const [keyword, setKeyword] = useState("");

  const friends = useMemo(() => {
    const search = keyword.trim().toLowerCase();
    if (!search) return friendList.slice(0, 50);
    return friendList
      .filter(
        (friend) =>
          friend.userID.toLowerCase().includes(search) ||
          (friend.nickname ?? "").toLowerCase().includes(search),
      )
      .slice(0, 50);
  }, [friendList, keyword]);

  return (
    <div className="w-64 overflow-hidden rounded-lg border border-[var(--gap-text)] bg-white shadow-lg">
      <div className="border-b border-[var(--gap-text)] p-2">
        <Input
          size="small"
          allowClear
          placeholder="搜索好友"
          value={keyword}
          onChange={(event) => setKeyword(event.target.value)}
        />
      </div>
      <div className="max-h-60 overflow-y-auto p-1">
        {friends.map((friend) => (
          <div
            key={friend.userID}
            className="flex cursor-pointer items-center gap-2 rounded px-2 py-1.5 hover:bg-[var(--primary-active)]"
            onClick={() => {
              onSend({
                userID: friend.userID,
                nickname: friend.nickname ?? friend.userID,
                faceURL: friend.faceURL ?? "",
              });
              closePop();
            }}
          >
            <OIMAvatar size={28} src={friend.faceURL} text={friend.nickname} />
            <span className="truncate text-sm">{friend.nickname ?? friend.userID}</span>
          </div>
        ))}
        {!friends.length && (
          <div className="py-8 text-center text-xs text-[var(--sub-text)]">
            未找到好友
          </div>
        )}
      </div>
    </div>
  );
};

export default CardPanel;
