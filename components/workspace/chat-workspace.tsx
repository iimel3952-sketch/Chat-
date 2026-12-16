"use client";

import {
  Archive,
  AtSign,
  Bell,
  CheckCheck,
  CircleHelp,
  MessageCircle,
  MoreHorizontal,
  Paperclip,
  Phone,
  Plus,
  Search,
  Send,
  Settings,
  Smile,
  Users,
  Video
} from "lucide-react";
import { useState } from "react";
import { getSupabaseClient } from "@/lib/supabase/client";
import { useChatStore, type ChatFolder } from "@/stores/chat-store";

const folders: ChatFolder[] = [
  "All",
  "Unread",
  "Personal",
  "Groups",
  "Channels",
  "Bots"
];

const conversations = [
  { initials: "AM", name: "Alex Morgan", preview: "That sounds good — talk soon!", time: "10:42" },
  { initials: "DS", name: "Design Studio", preview: "Maya: shared the latest mockups", time: "09:18" },
  { initials: "TR", name: "Trip Planning", preview: "You: I’ll book the train tickets", time: "Yesterday" },
  { initials: "NP", name: "News & Product", preview: "New post: What we’re building", time: "Yesterday" },
  { initials: "BT", name: "Reminder Bot", preview: "Your weekly summary is ready", time: "Mon" }
];

export function ChatWorkspace() {
  const [query, setQuery] = useState("");
  const activeFolder = useChatStore((state) => state.activeFolder);
  const setActiveFolder = useChatStore((state) => state.setActiveFolder);
  const filtered = conversations.filter((chat) =>
    chat.name.toLowerCase().includes(query.toLowerCase())
  );
  const configured = Boolean(getSupabaseClient());

  return (
    <main className="workspace">
      <nav className="rail" aria-label="Main navigation">
        <div className="brand-mark"><MessageCircle size={22} /></div>
        <button className="rail-button active" aria-label="Chats"><MessageCircle size={20} /></button>
        <button className="rail-button" aria-label="Contacts"><Users size={20} /></button>
        <button className="rail-button" aria-label="Archive"><Archive size={20} /></button>
        <div className="rail-spacer" />
        <button className="rail-button" aria-label="Help"><CircleHelp size={20} /></button>
        <button className="rail-button" aria-label="Settings"><Settings size={20} /></button>
        <div className="avatar you" aria-label="Your profile">YO</div>
      </nav>

      <aside className="sidebar">
        <header className="sidebar-header">
          <h1>Messages</h1>
          <div className="header-actions">
            <button className="icon-button" aria-label="Notifications"><Bell size={18} /></button>
            <button className="icon-button" aria-label="New chat"><Plus size={19} /></button>
          </div>
        </header>
        <label className="search-box">
          <Search size={17} />
          <input
            aria-label="Search conversations"
            placeholder="Search conversations"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
          />
        </label>
        <div className="folder-tabs" role="tablist" aria-label="Chat folders">
          {folders.map((folder) => (
            <button
              className={`folder-tab${activeFolder === folder ? " selected" : ""}`}
              key={folder}
              onClick={() => setActiveFolder(folder)}
              role="tab"
              aria-selected={activeFolder === folder}
            >
              {folder}
            </button>
          ))}
        </div>
        <div className="section-label">Status</div>
        <div className="status-row">
          <div className="status-ring"><div className="avatar you">YO</div></div>
          <div className="person-copy">
            <strong>Your status</strong>
            <span>Share an update</span>
          </div>
          <button className="icon-button" aria-label="Add status"><Plus size={17} /></button>
        </div>
        <div className="section-label">Recent chats</div>
        <div className="chat-list">
          {filtered.map((chat, index) => (
            <button
              className={`chat-item${index === 0 ? " selected" : ""}`}
              key={chat.name}
              type="button"
            >
              <div className="avatar">{chat.initials}</div>
              <div className="person-meta">
                <div className="person-copy">
                  <strong>{chat.name}</strong>
                  <span>{chat.preview}</span>
                </div>
                <span className="chat-time">{chat.time}</span>
              </div>
            </button>
          ))}
        </div>
      </aside>

      <section className="conversation" aria-label="Conversation with Alex Morgan">
        <header className="conversation-header">
          <div className="conversation-person">
            <div className="avatar">AM</div>
            <div>
              <strong>Alex Morgan</strong>
              <span>online</span>
            </div>
          </div>
          <div className="conversation-actions">
            <button className="icon-button" aria-label="Start voice call"><Phone size={18} /></button>
            <button className="icon-button" aria-label="Start video call"><Video size={19} /></button>
            <button className="icon-button" aria-label="More conversation options"><MoreHorizontal size={20} /></button>
          </div>
        </header>
        <div className="message-area">
          <div className="date-chip">Today</div>
          <div className="message-bubble">
            Hey! Are we still on for coffee this afternoon?
            <span className="message-time">10:38</span>
          </div>
          <div className="message-bubble outgoing">
            Absolutely. I’ll meet you at the usual place around 3.
            <span className="message-time">10:40 <CheckCheck size={13} /></span>
          </div>
          <div className="message-bubble">
            Perfect, see you then!
            <span className="message-time">10:42</span>
          </div>
          {!configured && (
            <div className="setup-note">
              Preview mode: add your Supabase URL and anon key to <code>.env.local</code>, then apply
              the migration in <code>supabase/migrations</code> to connect a backend.
            </div>
          )}
        </div>
        <form className="message-composer" onSubmit={(event) => event.preventDefault()}>
          <button className="icon-button" type="button" aria-label="Attach a file"><Paperclip size={18} /></button>
          <input aria-label="Write a message" placeholder="Write a message..." />
          <button className="icon-button" type="button" aria-label="Add emoji"><Smile size={19} /></button>
          <button className="icon-button" type="button" aria-label="Mention someone"><AtSign size={18} /></button>
          <button className="send-button" type="submit" aria-label="Send message"><Send size={17} /></button>
        </form>
      </section>
    </main>
  );
}
