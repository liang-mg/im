import { GroupItem, MessageItem } from "@openim/wasm-client-sdk/lib/types/entity";
import mitt from "mitt";

import { ChooseModalState } from "@/pages/common/ChooseModal";
import { CheckListItem } from "@/pages/common/ChooseModal/ChooseBox/CheckItem";
import { InviteData } from "@/pages/common/RtcCallModal/data";

type EmitterEvents = {
  OPEN_USER_CARD: OpenUserCardParams;
  OPEN_GROUP_CARD: GroupItem;
  OPEN_CHOOSE_MODAL: ChooseModalState;
  CHAT_LIST_SCROLL_TO_BOTTOM: void;
  JUMP_TO_MESSAGE: { conversationID: string; clientMsgID: string };
  LOCATE_MESSAGE: string;
  OPEN_RTC_MODAL: InviteData;
  // message store
  PUSH_NEW_MSG: MessageItem;
  UPDATE_ONE_MSG: MessageItem;
  CLEAR_CHAT_HISTORY: void;

  SELECT_USER: SelectUserParams;
  GROUP_VOICE_CALL_INVITE: { userIDList: string[]; mediaType?: "audio" | "video" };
  /** 通话中邀请新成员加入当前房间 */
  ADD_RTC_MEMBER_INVITE: { userIDList: string[] };
};

export type SelectUserParams = {
  notConversation: boolean;
  choosedList: CheckListItem[];
};

export type OpenUserCardParams = {
  userID?: string;
  groupID?: string;
  isSelf?: boolean;
  notAdd?: boolean;
};

const emitter = mitt<EmitterEvents>();

export const emit = emitter.emit.bind(emitter);

export default emitter;
