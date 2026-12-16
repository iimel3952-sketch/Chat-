import { create } from "zustand";

export type ChatFolder = "All" | "Unread" | "Personal" | "Groups" | "Channels" | "Bots";

interface ChatState {
  activeChatId: string | null;
  activeFolder: ChatFolder;
  unreadCount: number;
  setActiveChat: (chatId: string | null) => void;
  setActiveFolder: (folder: ChatFolder) => void;
  setUnreadCount: (count: number) => void;
}

export const useChatStore = create<ChatState>((set) => ({
  activeChatId: null,
  activeFolder: "All",
  unreadCount: 0,
  setActiveChat: (activeChatId) => set({ activeChatId }),
  setActiveFolder: (activeFolder) => set({ activeFolder }),
  setUnreadCount: (unreadCount) => set({ unreadCount })
}));
