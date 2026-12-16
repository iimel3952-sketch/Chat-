export type ChatType = "direct" | "group" | "channel";
export type ChatRole = "owner" | "admin" | "member";
export type MessageType = "text" | "image" | "video" | "file" | "audio" | "system";

export interface ChatSummary {
  id: string;
  type: ChatType;
  title: string | null;
  is_public: boolean;
  created_at: string;
}

export interface MessageSummary {
  id: string;
  chat_id: string;
  sender_id: string | null;
  body: string | null;
  message_type: MessageType;
  created_at: string;
}
