import { t } from "i18next";
import { FC } from "react";

import { emit } from "@/utils/events";

import { IMessageItemProps } from ".";

const CardBubbleIcon = () => (
  <svg width="30" height="30" viewBox="0 0 32 30" fill="none" aria-hidden="true">
    <path
      d="M7 3.5H25C28.6 3.5 31.5 6.4 31.5 10V19C31.5 22.6 28.6 25.5 25 25.5H13.5L7.5 29.5V25.5H7C3.4 25.5 0.5 22.6 0.5 19V10C0.5 6.4 3.4 3.5 7 3.5Z"
      stroke="currentColor"
      strokeWidth="2.6"
      strokeLinejoin="round"
    />
    <circle cx="10" cy="14.5" r="2" fill="currentColor" />
    <circle cx="16" cy="14.5" r="2" fill="currentColor" />
    <circle cx="22" cy="14.5" r="2" fill="currentColor" />
  </svg>
);

const CardMessageRender: FC<IMessageItemProps> = ({ message }) => {
  const card = message.cardElem;

  return (
    <div
      className="w-[220px] cursor-pointer overflow-hidden rounded-lg"
      onClick={() => {
        if (card?.userID) emit("OPEN_USER_CARD", { userID: card.userID });
      }}
    >
      <div
        className="flex items-center gap-2.5 px-3 py-3"
        style={{ backgroundColor: "var(--chat-bubble-sender)" }}
      >
        <span className="text-[var(--text)]">
          <CardBubbleIcon />
        </span>
        <span className="truncate text-sm font-medium text-[var(--text)]">
          {card?.nickname || card?.userID}
        </span>
      </div>
      <div className="bg-white px-3 py-2.5">
        <span className="text-sm text-[var(--sub-text)]">
          {t("placeholder.personalCard")}
        </span>
      </div>
    </div>
  );
};

export default CardMessageRender;
