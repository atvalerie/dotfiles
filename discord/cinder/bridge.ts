/*
 * Discord state for the desktop. Builds one snapshot of what the bar cares about
 * (you, voice, your stream, unread DMs) whenever a store it reads changes, and hands
 * it to the main process, which serves it on $XDG_RUNTIME_DIR/cinder-discord.sock.
 * Commands come back the same way (see command()).
 */

import { findByPropsLazy, findStoreLazy } from "@webpack";
import {
    ApplicationStreamingStore, ChannelStore, FluxDispatcher, GuildStore, MediaEngineStore, MessageStore,
    NavigationRouter, PresenceStore, ReadStateStore, RelationshipStore, RTCConnectionStore,
    SelectedChannelStore, UserStore, VoiceStateStore
} from "@webpack/common";

const SpeakingStore = findStoreLazy("SpeakingStore");
const VoiceActions = findByPropsLazy("toggleSelfMute", "toggleSelfDeaf");
const ChannelActions = findByPropsLazy("selectVoiceChannel", "selectChannel");

// PNG: Qt (the bar) has no WebP decoder by default
function avatar(u: any) {
    try {
        const url: string = u?.getAvatarURL?.(undefined, 64, false) ?? "";
        return url.startsWith("/") ? "https://discord.com" + url : url.replace(/\.webp(?=\?|$)/, ".png");
    } catch { return ""; }
}
function name(u: any) {
    return u?.globalName || u?.username || "";
}
function streamKey(s: any) {
    return s.streamType === "guild"
        ? `guild:${s.guildId}:${s.channelId}:${s.ownerId}`
        : `call:${s.channelId}:${s.ownerId}`;
}

function voice() {
    const id = SelectedChannelStore.getVoiceChannelId();
    if (!id) return null;
    const ch = ChannelStore.getChannel(id);
    const guild = ch?.guild_id ? GuildStore.getGuild(ch.guild_id) : null;
    const states = Object.values(VoiceStateStore.getVoiceStatesForChannel(id) ?? {}) as any[];
    const members = states.map(s => {
        const u = UserStore.getUser(s.userId);
        return {
            id: s.userId,
            name: name(u),
            avatar: avatar(u),
            mute: !!(s.selfMute || s.mute),
            deaf: !!(s.selfDeaf || s.deaf),
            speaking: !!SpeakingStore?.isSpeaking?.(s.userId),
            streaming: !!s.selfStream,
            video: !!s.selfVideo,
        };
    });
    let channelName = ch?.name || "";
    if (!channelName && ch) channelName = (ch.recipients ?? []).map((r: string) => name(UserStore.getUser(r))).join(", ");
    return {
        channelId: id,
        channel: channelName,
        guild: guild?.name ?? (ch?.isDM?.() || ch?.isGroupDM?.() ? "Call" : ""),
        state: RTCConnectionStore.getState?.() ?? "",
        ping: Math.round(RTCConnectionStore.getAveragePing?.() ?? 0),
        lastPing: Math.round(RTCConnectionStore.getLastPing?.() ?? 0),
        members,
    };
}

function stream() {
    const s = ApplicationStreamingStore.getCurrentUserActiveStream?.();
    if (!s) return null;
    const me = UserStore.getCurrentUser()?.id;
    const key = streamKey(s);
    const viewers = (ApplicationStreamingStore.getViewerIds?.(key) ?? []).filter((v: string) => v !== me);
    return {
        key,
        state: s.state ?? "",
        viewers: viewers.length,
        viewerNames: viewers.map((v: string) => name(UserStore.getUser(v))),
    };
}

function lastMessage(channelId: string) {
    try {
        const m = MessageStore.getMessages(channelId)?.last?.();
        if (!m) return null;
        return { author: name(m.author), content: (m.content || (m.attachments?.length ? "attachment" : "")).slice(0, 140) };
    } catch { return null; }
}

function dms() {
    const out: any[] = [];
    const chans = ChannelStore.getMutablePrivateChannels?.() ?? {};
    for (const ch of Object.values(chans) as any[]) {
        const count = ReadStateStore.getMentionCount(ch.id);
        if (!count) continue;
        const group = ch.type === 3;
        const users = (ch.recipients ?? []).map((r: string) => UserStore.getUser(r)).filter(Boolean);
        out.push({
            id: ch.id,
            group,
            name: ch.name || users.map(name).join(", "),
            avatar: group ? "" : avatar(users[0]),
            count,
            last: lastMessage(ch.id),
            lastId: ch.lastMessageId ?? "0",
        });
    }
    // newest first (snowflakes grow with time; compare as big numbers)
    out.sort((a, b) => (BigInt(b.lastId) > BigInt(a.lastId) ? 1 : -1));
    return out;
}

export function snapshot() {
    const me = UserStore.getCurrentUser();
    return {
        v: 1,
        me: me ? {
            id: me.id,
            name: name(me),
            avatar: avatar(me),
            status: PresenceStore.getStatus(me.id),
            mute: !!MediaEngineStore.isSelfMute(),
            deaf: !!MediaEngineStore.isSelfDeaf(),
            video: !!MediaEngineStore.isVideoEnabled?.(),
        } : null,
        voice: voice(),
        stream: stream(),
        dms: dms(),
        friendRequests: RelationshipStore.getPendingCount?.() ?? 0,
    };
}

/** Commands from the desktop: one JSON object per line, { cmd, ...args }. */
export function command(line: string) {
    let c: any;
    try { c = JSON.parse(line); } catch { return; }
    switch (c.cmd) {
        case "mute": VoiceActions.toggleSelfMute({ location: "Cinder" }); break;
        case "deafen": VoiceActions.toggleSelfDeaf({ location: "Cinder" }); break;
        case "video": VoiceActions.setVideoEnabled(!MediaEngineStore.isVideoEnabled()); break;
        case "disconnect": ChannelActions.selectVoiceChannel(null); break;
        case "startStream": {
            // Discord's own Go Live flow (source picker included) starts from its button
            const b = document.querySelector<HTMLElement>('[aria-label="Share Your Screen"], [aria-label="Share Screen"], [aria-label="Stream"]');
            b?.click();
            break;
        }
        case "stopStream": {
            const s = ApplicationStreamingStore.getCurrentUserActiveStream?.();
            if (s) FluxDispatcher.dispatch({ type: "STREAM_STOP", streamKey: streamKey(s), appContext: "APP" });
            break;
        }
        case "open":
            if (c.channel) NavigationRouter.transitionTo(c.guild ? `/channels/${c.guild}/${c.channel}` : `/channels/@me/${c.channel}`);
            break;
        case "openVoice": {
            const id = SelectedChannelStore.getVoiceChannelId();
            const ch = id && ChannelStore.getChannel(id);
            if (ch) NavigationRouter.transitionTo(`/channels/${ch.guild_id ?? "@me"}/${ch.id}`);
            break;
        }
    }
}

// ---- publishing: on any change of the stores above, coalesced; ping is polled
const stores = () => [
    SelectedChannelStore, VoiceStateStore, MediaEngineStore, RTCConnectionStore, ApplicationStreamingStore,
    ReadStateStore, ChannelStore, PresenceStore, RelationshipStore, SpeakingStore
].filter(s => s?.addChangeListener);

let timer: ReturnType<typeof setTimeout> | undefined;
let poll: ReturnType<typeof setInterval> | undefined;
let send: ((json: string) => void) | null = null;

function schedule() {
    if (timer) return;
    timer = setTimeout(() => {
        timer = undefined;
        try { send?.(JSON.stringify(snapshot())); } catch (e) { console.error("[Cinder] bridge", e); }
    }, 80);
}

export function startBridge(publish: (json: string) => void) {
    send = publish;
    for (const s of stores()) s.addChangeListener(schedule);
    poll = setInterval(schedule, 2000);
    schedule();
}

export function stopBridge() {
    for (const s of stores()) s.removeChangeListener(schedule);
    clearInterval(poll);
    clearTimeout(timer);
    timer = undefined;
    send = null;
}
