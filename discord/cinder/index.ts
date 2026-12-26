/*
 * Cinder: makes Discord part of the desktop in ~/dotfiles (see PLAN.md, "Discord
 * integration"). Copied into ~/src/vencord/src/userplugins/cinder and built with Vencord
 * by bin/discord-build.
 *
 * Layer 1, the look: Discord's design tokens all point into primitive colour ramps
 * (--neutral-1..100, --blurple-1..100, ...). Cinder keeps each step's lightness and
 * re-tints it from theme/current.json: greys become the palette's browns, blurple its
 * accent, green/red/yellow its success/error/warn. Fonts from theme/fonts.json, every
 * radius 0, rounded avatar and server icon masks off. Palette changes apply live.
 * Later layers: component patches, the state stream to the desktop hub.
 */

import { Settings } from "@api/Settings";
import ErrorBoundary from "@components/ErrorBoundary";
import definePlugin, { PluginNative } from "@utils/types";
import { React, useEffect, useRef, UserProfileStore, useState } from "@webpack/common";

import { command, startBridge, stopBridge } from "./bridge";

const Native = VencordNative.pluginHelpers.Cinder as PluginNative<typeof import("./native")>;

type HSL = [number, number, number];   // h 0..360, s 0..100, l 0..100

function hexToHsl(hex: string): HSL {
    const n = parseInt(hex.replace("#", "").slice(0, 6), 16);
    const r = (n >> 16 & 255) / 255, g = (n >> 8 & 255) / 255, b = (n & 255) / 255;
    const max = Math.max(r, g, b), min = Math.min(r, g, b), l = (max + min) / 2;
    if (max === min) return [0, 0, l * 100];
    const d = max - min, s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    const h = max === r ? (g - b) / d + (g < b ? 6 : 0) : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
    return [h * 60, s * 100, l * 100];
}
const fmt = ([h, s, l]: HSL) => `${h.toFixed(1)} ${s.toFixed(1)}% ${l.toFixed(2)}%`;

// Discord's own lightness per ramp step, read once before Cinder overrides it
const base: Record<string, number[]> = {};
function baseRamp(name: string): number[] {
    if (base[name]) return base[name];
    const cs = getComputedStyle(document.documentElement);
    const out: number[] = [];
    for (let i = 1; i <= 100; i++) {
        const m = cs.getPropertyValue(`--${name}-${i}-hsl`).trim().match(/([\d.]+)%\s*$/);
        out[i] = m ? parseFloat(m[1]) : NaN;
    }
    if (out.some(l => !isNaN(l))) base[name] = out;   // only keep a ramp once Discord's CSS is in
    return out;
}

// greys: hue and saturation follow the palette's own colours at that lightness
function neutralRamp(c: Record<string, string>) {
    const anchors = ["bg", "surface", "overlay", "bar", "barBorder", "textMute", "textDim", "text"]
        .filter(k => c[k]).map(k => hexToHsl(c[k])).sort((a, b) => a[2] - b[2]);
    const at = (l: number): HSL => {
        if (l <= anchors[0][2]) return [anchors[0][0], anchors[0][1], l];
        for (let i = 1; i < anchors.length; i++) {
            const a = anchors[i - 1], b = anchors[i];
            if (l <= b[2]) {
                const t = (l - a[2]) / Math.max(0.001, b[2] - a[2]);
                return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, l];
            }
        }
        const z = anchors[anchors.length - 1];
        return [z[0], z[1], l];
    };
    return baseRamp("neutral").map((l, i) => isNaN(l) ? "" : `--neutral-${i}-hsl:${fmt(at(l))}`).filter(Boolean);
}

// a hue ramp: the anchor's hue and saturation at Discord's lightness steps
function hueRamp(names: string[], hex: string) {
    const [h, s] = hexToHsl(hex);
    return names.flatMap(name => baseRamp(name).map((l, i) =>
        isNaN(l) ? "" : `--${name}-${i}-hsl:${fmt([h, l > 90 || l < 10 ? s * 0.6 : s, l])}`).filter(Boolean));
}

function rgba(hex: string, a: number) {
    const n = parseInt(hex.slice(1, 7), 16);
    return `rgba(${n >> 16 & 255}, ${n >> 8 & 255}, ${n & 255}, ${a})`;
}

// Glass: the window is see-through and Hyprland blurs the sky behind it. One coat of
// the surface colour at the theme's window glass carries the whole app; the layers on
// it (server list, channels, chat) only darken a little, so they don't stack up into
// an opaque block. Floating things stay nearly solid and blur what's under them.
function glassCss(theme: any) {
    // its own level (glass.discord in the scheme), lighter than other windows by default:
    // Discord is mostly big flat areas, so a thinner coat still reads fine
    const c = theme.colors, a = theme.glass?.discord ?? 0.55;
    return `
html, body { background: transparent !important; background-image: none !important; }
#app-mount, [class*="appMount_"] { background: ${rgba(c.surface, a)} !important; }
:root, .theme-dark, .theme-darker, .theme-midnight, .visual-refresh {
  --background-base-lowest: rgba(0, 0, 0, 0.12) !important;
  --background-base-lower: rgba(0, 0, 0, 0.05) !important;
  --background-base-low: rgba(255, 255, 255, 0.02) !important;
  --background-secondary-alt: rgba(0, 0, 0, 0.07) !important;
  --background-gradient-lowest: transparent !important;
  --background-gradient-lower: transparent !important;
  --background-gradient-low: transparent !important;
  --background-gradient-high: transparent !important;
  --background-gradient-higher: transparent !important;
  --background-gradient-highest: transparent !important;
  --background-gradient-chat: transparent !important;
  --background-gradient-app-frame: transparent !important;
  --background-surface-high: ${rgba(c.surface, 0.95)} !important;
  --background-surface-higher: ${rgba(c.overlay ?? c.surface, 0.96)} !important;
  --background-surface-highest: ${rgba(c.overlay ?? c.surface, 0.97)} !important;
}
/* (not dialogs: a backdrop-filter makes an element the frame for its fixed children,
   which throws the image viewer's image and buttons off) */
[class*="menu_"], [class*="popout_"], [class*="tooltip_"] { backdrop-filter: blur(18px); }
/* things that sit over scrolling content frost it instead of showing it through:
   the account / voice panel, channel headers, the message box */
section[class*="panels_"], [class*="subtitleContainer_"], section[class*="title_"],
form[class*="form_"] [class*="channelTextArea_"] {
  background: ${rgba(c.surface, 0.4)} !important; backdrop-filter: blur(22px) !important;
}
/* full-screen layers (settings and the like) cover the app under them */
[class*="layers_"] > [class*="layer_"] ~ [class*="layer_"] { background: ${rgba(c.surface, 0.94)} !important; backdrop-filter: blur(22px); }
/* the status ring is cut in the panel colour: on glass, use the solid surface */
rect[mask*="svg-mask-status"]:not([mask*="typing"]) { stroke: ${c.surface} !important; }
`;
}

function css(theme: any, fonts: any, glass = false) {
    const c = theme.colors;
    const [ah] = hexToHsl(c.surface);
    const vars = [
        ...neutralRamp(c),
        ...hueRamp(["blurple", "brand-new"], c.accent),
        ...hueRamp(["green", "green-new"], c.success),
        ...hueRamp(["red", "red-new"], c.error),
        ...hueRamp(["yellow", "yellow-new"], c.warn),
        // the white overlays (hover, selected, borders) get the palette's warmth
        ...baseRamp("opacity").map((l, i) => isNaN(l) ? "" : `--opacity-${i}-hsl:${fmt([ah, 18, l])}`).filter(Boolean),
        `--font-primary:"${fonts.ui.family}", sans-serif`,
        `--font-display:"${fonts.ui.family}", sans-serif`,
        `--font-headline:"${fonts.ui.family}", sans-serif`,
        `--font-code:"${fonts.mono.family}", monospace`,
        ...["none", "xs", "sm", "md", "lg", "xl", "xxl", "round"].map(r => `--radius-${r}:0px`),
    ];
    return `:root, .theme-dark, .theme-darker, .theme-midnight, .theme-light, .visual-refresh {
${vars.map(v => "  " + v + " !important;").join("\n")}
}
/* no rounding anywhere: Cinder is square */
*, *::before, *::after { border-radius: 0 !important; }
/* rounding masks off (avatars, server icons); status masks draw shapes, handled below */
foreignObject[mask]:not([mask*="svg-mask-status"]),
svg [mask]:not([mask*="svg-mask-status"]):not([class*="cursorDefault_"] > rect) { mask: none !important; }
/* the animated status (DM list and others) draws through its own mask: keep it, make it square */
svg[class*="cursorDefault_"] mask rect { rx: 0 !important; ry: 0 !important; }
/* status: a small flat square with a ring in the panel colour instead of Discord's round
   cut-outs. Mobile's box is taller than wide, so it stays a small upright "phone". The
   typing dots keep their shape. */
rect[mask*="svg-mask-status"]:not([mask*="typing"]) {
  mask: none !important;
  transform: translate(32%, 32%) scale(0.72); transform-box: fill-box; transform-origin: center;
  stroke: var(--background-base-lower); stroke-width: 3px; paint-order: stroke;
}
rect[mask*="svg-mask-status-online"] { fill: ${c.success} !important; }
rect[mask*="svg-mask-status-idle"] { fill: ${c.warn} !important; }
rect[mask*="svg-mask-status-dnd"] { fill: ${c.error} !important; }
rect[mask*="svg-mask-status-streaming"], rect[mask*="svg-mask-status-screenshare"] { fill: ${c.accent} !important; }
rect[mask*="svg-mask-status-offline"] {
  fill: var(--background-base-lower) !important;
  stroke: ${c.textMute}; stroke-width: 2px; paint-order: fill;
}
/* the status square hangs off the avatar's corner, so let it out of the avatar's svg */
svg:has(> rect[mask*="svg-mask-status"]), svg:has(rect[mask*="svg-mask-status"]) { overflow: visible !important; }

/* ---- removals: upsells and features that aren't used ---- */
/* home: the Active Now column, and Nitro, Shop and Quests above the DMs */
[class*="nowPlayingColumn_"] { display: none !important; }
li[class*="channel_"]:has(a[href="/store"], a[href="/shop"], a[href="/quest-home"]) { display: none !important; }
/* server sidebar: Discover */
[class*="listItem_"]:has([data-list-item-id="guildsnav___guild-discover-button"]) { display: none !important; }
/* voice: activities and soundboard (call bar, user panel), the invite/activity tile */
[class*="attachedCaretButtonContainer_"]:has(> * > button[aria-label="Start An Activity"]),
[class*="attachedCaretButtonContainer_"]:has(button[aria-label="Start An Activity"]),
[class*="attachedCaretButtonContainer_"]:has(button[aria-label="Open Soundboard"]),
[class*="tile_"]:has([class*="singleUserRoot_"]) { display: none !important; }

/* voice panel as one compact row: channel and ping, then camera, screenshare,
   noise suppression, disconnect (activities and soundboard are patched out) */
section[class*="panels_"] > [class*="wrapper_"] > [class*="container_"] {
  display: flex !important; flex-direction: row !important; flex-wrap: nowrap !important;
  align-items: center !important; gap: 2px; padding: 6px 8px !important;
}
section[class*="panels_"] [class*="connection_"] { display: contents !important; }
section[class*="panels_"] [class*="connection_"] > [class*="inner_"] { order: 1; flex: 1 1 auto; min-width: 0; }
section[class*="panels_"] [class*="actionButtons_"] {
  order: 2; display: flex !important; gap: 2px; padding: 0 !important; margin: 0 !important; flex: 0 0 auto;
}
section[class*="panels_"] [class*="actionButtons_"] > span:empty { display: none; }
section[class*="panels_"] [class*="actionButtons_"] button {
  width: 32px !important; min-width: 32px !important; height: 32px !important; padding: 0 !important; flex: 0 0 32px !important;
}
section[class*="panels_"] [class*="voiceButtonsContainer_"] {
  order: 3; flex: 0 0 auto; display: flex !important; align-items: center !important; gap: 2px;
}
/* both button groups: the same 32px box, no margins, on one line */
section[class*="panels_"] [class*="actionButtons_"],
section[class*="panels_"] [class*="voiceButtonsContainer_"] { align-self: center !important; height: 32px; }
section[class*="panels_"] [class*="actionButtons_"] button,
section[class*="panels_"] [class*="voiceButtonsContainer_"] button {
  width: 32px !important; min-width: 32px !important; height: 32px !important; min-height: 32px !important;
  padding: 0 !important; margin: 0 !important; flex: 0 0 32px !important;
  display: flex !important; align-items: center !important; justify-content: center !important;
}

/* the animated nameplate behind your name in the account panel */
section[class*="panels_"] [class*="fitInAccount_"] { display: none !important; }

/* call grid (CallGrid above): groups centred, tiles fill their slot exactly */
.cinder-grid {
  width: 100%; height: 100%; box-sizing: border-box; overflow: hidden;
  display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px;
}
.cinder-group { display: flex; flex-wrap: wrap; justify-content: center; gap: 8px; }
.cinder-tile { position: relative; flex: 0 0 auto; }
.cinder-tile > *, .cinder-tile [class*="tile_"] {
  width: 100% !important; height: 100% !important; margin: 0 !important; aspect-ratio: auto !important;
}
/* a person's square is their avatar, edge to edge */
.cinder-person [class*="background_"] { background: none !important; }
.cinder-person [class*="avatarWrapper_"] {
  position: absolute !important; inset: 0 !important; width: 100% !important; height: 100% !important;
}
.cinder-person [class*="avatarWrapper_"] svg,
.cinder-person [class*="avatarWrapper_"] foreignObject,
.cinder-person [class*="avatarWrapper_"] img { width: 100% !important; height: 100% !important; }
.cinder-person [class*="avatarWrapper_"] img { object-fit: cover; }

/* profile popouts: the empty set-a-status bubble with its rotating prompts
   ("Choose your character class"); a real custom status still shows */
[class*="container_"]:has(> [class*="outer_"] [class*="addStatusPrompt_"]),
[class*="referenceContainer_"]:has([class*="addStatusPrompt_"]) { display: none !important; }

/* avatars: the dark disc Discord puts behind the status on big avatars */
[class*="wrapper_"][role="img"] > svg > circle[fill="black"] { display: none !important; }
/* "+ Badges": the empty badge list's add button (badges are filtered out) */
[class*="managed_"][class*="customizable_"]:has(> button[class*="emptyState_"]) { display: none !important; }
/* profile editor: "NEW" badges and the promo line under a heading ("Try ... Font") */
[class*="labelBadge_"], [class*="labelBadge_"] + div { display: none !important; }

/* full profile: with badges and widgets gone there's room, so the avatar moves up
   into the banner and everything below follows */
main[class*="profile_"] [class*="profileHeader_"] > [class*="avatar_"] { transform: translateY(-44px); }
main[class*="profile_"] [class*="profileHeader_"] { margin-bottom: -44px; }

/* ---- chat ---- */
/* display name styles: the person's colour stays, the fonts and effects go */
[class*="dnsFont_"] { font-family: var(--font-primary) !important; letter-spacing: normal !important; }
[style*="--custom-display-name-styles-main-color"] [class*="innerContainer_"],
[style*="--custom-display-name-styles-main-color"] [class*="innerContainer_"] * {
  color: var(--custom-display-name-styles-main-color) !important;
  -webkit-text-fill-color: currentColor !important; -webkit-text-stroke: 0 !important;
  background: none !important; text-shadow: none !important; filter: none !important; animation: none !important;
}
[style*="--custom-display-name-styles-main-color"] [class*="innerContainer_"]::before,
[style*="--custom-display-name-styles-main-color"] [class*="innerContainer_"]::after { display: none !important; }

/* messages: square avatars, a touch smaller, the name line tight */
[class*="cozyMessage_"] img[class*="avatar_"] { border-radius: 0 !important; width: 36px !important; height: 36px !important; }
[class*="cozyMessage_"] [class*="header_"] { line-height: 1.25rem; }
[class*="cozyMessage_"][class*="groupStart_"] { margin-top: 10px !important; }
/* hovered / highlighted messages: a flat tint with an accent edge */
[class*="messageListItem_"] > [class*="message_"]:hover { background: rgba(255,255,255,0.025) !important; }
[class*="message_"][class*="mentioned_"] { background: ${c.accent}14 !important; box-shadow: inset 2px 0 0 ${c.accent} !important; }
/* date dividers: a thin rule, label in the accent */
[class*="divider_"][class*="hasContent_"] [class*="content_"] { color: ${c.accent} !important; background: var(--background-base-lower) !important; font-weight: 600; }
/* the hover action bar */
[class*="buttonsInner_"] { border: 1px solid var(--border-subtle) !important; box-shadow: none !important; border-radius: 0 !important; }
[class*="hoverBarButton_"] { border-radius: 0 !important; }
/* reactions: flat chips, yours in the accent */
[class*="reaction_"] { border-radius: 0 !important; background: transparent !important; border: 1px solid var(--border-subtle) !important; }
[class*="reaction_"][class*="reactionMe_"] { border-color: ${c.accent} !important; background: ${c.accent}1f !important; }
[class*="reactionBtn_"] { border-radius: 0 !important; }
/* embeds, replies, quotes, code: flat, 1px, accent edge */
[class*="embedFull_"] { border-radius: 0 !important; border-left: 2px solid ${c.accent}; }
[class*="repliedMessage_"]::before { border-radius: 0 !important; }
[class*="blockquoteDivider_"] { border-radius: 0 !important; background: ${c.accent} !important; width: 2px !important; }
[class*="markup_"] pre, [class*="markup_"] code, [class*="codeContainer_"] { border-radius: 0 !important; }
[class*="markup_"] pre { border: 1px solid var(--border-subtle) !important; }
[class*="imageWrapper_"], [class*="mosaicItem_"], [class*="visualMediaItemContainer_"] img { border-radius: 0 !important; }
/* composer: a slim flat bar with a 1px border */
[class*="channelTextArea_"] [class*="scrollableContainer_"] { border-radius: 0 !important; border: 1px solid var(--border-subtle) !important; box-shadow: none !important; }
[class*="channelTextArea_"]:focus-within [class*="scrollableContainer_"] { border-color: ${c.accent} !important; }

/* no title bar: Hyprland manages the window. The window buttons (system bar) and the
   top bar (back / forward, title, inbox, help) go, and the layout's row for them */
:root, html, .platform-linux { --custom-app-top-bar-height: 0px !important; }
[class*="systemBar_"][class*="fixed_"], [class*="base_"] > [class*="bar_"][class*="desktop_"] { display: none !important; }
/* the server list used to start under the bar: give its top the same gap as the sides */
nav[aria-label="Servers sidebar"] [class*="scroller_"] { padding-top: 12px !important; }

/* profile banners: no round cutout around the (square) avatar */
[class*="banner_"][style*="--custom-cutout-radius"] { mask: none !important; -webkit-mask: none !important; }

/* Nitro avatar decorations: round frame art over square avatars, and they push the
   status around */
[class*="avatarDecoration_"] { display: none !important; }
${glass ? glassCss(theme) : ""}`;
}

let el: HTMLStyleElement | null = null;
let avatarObserver: MutationObserver | null = null;

// Profiles without widgets (Game Collection) and badges, everywhere they're shown:
// filtered where Discord reads them. One stable copy per profile object, so stores
// and React don't see a "new" profile on every read.
const lean = new WeakMap<object, any>();
let origGetUserProfile: ((...a: any[]) => any) | null = null;
// wishlists: every wishlist surface asks this first; with no ids there's nothing to show
let origGetWishlistIds: ((...a: any[]) => any) | null = null;
function leanProfile(p: any) {
    if (p == null || typeof p !== "object") return p;
    let c = lean.get(p);
    if (!c) {
        c = Object.assign(Object.create(Object.getPrototypeOf(p)), p, { widgets: [], badges: [] });
        lean.set(p, c);
    }
    return c;
}
function sharpen(img: Element) {
    if (!(img instanceof HTMLImageElement)) return;
    const big = img.src.replace(/([?&]size=)\d+/, "$1512");
    if (big !== img.src) img.src = big;
}

// ---------------------------------------------------------------- call grid
// Discord sizes every call tile the same (16:9). Cinder: screenshares get wide slots,
// people are squares that are entirely their avatar. Discord's own tiles still render
// inside (clicks, watching, menus work); each is a render function taking a width.
// A screenshare's key is its stream key ("guild:...:user", has ":"), a person's is
// their user id. "empty-tile" is the invite/activities tile: dropped.
const GAP = 8;
const MAX_SQUARE = 200;   // people stay a sensible size even alone in a call
const isStream = (p: any) => String(p?.id ?? "").includes(":");
function fit(n: number, w: number, h: number, aspect: number) {
    let best = { w: 0, cols: 1 };
    for (let cols = 1; cols <= n; cols++) {
        const rows = Math.ceil(n / cols);
        const tw = Math.min((w - (cols - 1) * GAP) / cols, ((h - (rows - 1) * GAP) / rows) * aspect);
        if (tw > best.w) best = { w: Math.floor(tw), cols };
    }
    return best;
}

function CallGrid(props: any) {
    const { className, children = [], keyExtractor, paddingTop = 0, paddingBottom = 0 } = props;
    const ref = useRef<HTMLDivElement>(null);
    const [size, setSize] = useState({ w: 0, h: 0 });
    useEffect(() => {
        if (!ref.current) return;
        // a popped-out call lives in another window: watch it with that window's
        // ResizeObserver (the main window's never sees the pop-out resize), and
        // measure on its resize events too
        const el = ref.current, win: any = el.ownerDocument?.defaultView ?? window;
        const measure = () => setSize({ w: el.clientWidth, h: el.clientHeight });
        const ro = new win.ResizeObserver(measure);
        ro.observe(el);
        win.addEventListener("resize", measure);
        measure();
        return () => { ro.disconnect(); win.removeEventListener("resize", measure); };
    }, []);

    const items = (children as ((w: number) => any)[])
        .map((render, i) => ({ render, key: String(keyExtractor?.(i) ?? i) }))
        .filter(t => t.key !== "empty-tile");
    const streams = items.filter(t => t.key.includes(":"));
    const people = items.filter(t => !t.key.includes(":"));

    const W = Math.max(0, size.w - 32), H = Math.max(0, size.h - paddingTop - paddingBottom);
    const strip = streams.length && people.length ? Math.min(150, H * 0.22) : H;   // people under streams
    const sq = people.length ? fit(people.length, W, strip, 1) : { w: 0, cols: 1 };
    sq.w = Math.min(sq.w, MAX_SQUARE);
    const st = streams.length ? fit(streams.length, W, H - (people.length ? sq.w * Math.ceil(people.length / sq.cols) + GAP : 0), 16 / 9) : { w: 0, cols: 1 };

    useEffect(() => { ref.current?.querySelectorAll(".cinder-person img").forEach(sharpen); });

    const h = React.createElement;
    const group = (list: typeof items, tw: number, th: number, cols: number, kind: string) =>
        h("div", { className: "cinder-group", style: { width: cols * tw + (cols - 1) * GAP } },
            list.map(t => h("div", { key: t.key, className: `cinder-tile cinder-${kind}`, style: { width: tw, height: th } }, t.render(tw))));

    return h("div", { ref, className: `${className ?? ""} cinder-grid`, style: { paddingTop, paddingBottom } },
        size.w > 0 && streams.length ? group(streams, st.w, Math.round(st.w * 9 / 16), st.cols, "stream") : null,
        size.w > 0 && people.length ? group(people, sq.w, sq.w, sq.cols, "person") : null);
}
const SafeCallGrid = ErrorBoundary.wrap(CallGrid, { noop: false });

export default definePlugin({
    name: "Cinder",
    description: "Cinder desktop integration: theme, layout fixes and state for the desktop shell",
    authors: [{ name: "Valerie", id: 0n }],
    enabledByDefault: true,

    // Layer 2: structure. Matches checked against Discord's code before building.
    patches: [
        {
            // bottom-left panels section
            find: '"--custom-app-panels-height"',
            replacement: [
                {
                    // the stream panel ("A window, screen, or app"): the screenshare
                    // button already shows when you're live
                    match: /\(0,\i\.jsx\)\(\i\.\i,\{section:\i\.\i\.ACTIVITY_PANEL,/,
                    replace: "false&&$&"
                },
                {
                    // the QuestBar: its lazy component becomes one that renders nothing
                    match: /(?=\(0,\i\.\i\)\(\{createPromise:\(\)=>[^;]{0,1500}?name:"QuestBar")/,
                    replace: "(()=>null)||"
                }
            ]
        },
        {
            // voice connection panel: its button row
            find: '"RTCConnectionMenu"',
            replacement: [
                {
                    // activities
                    match: /\i&&\(0,\i\.jsx\)\(\i,\{channel:\i,enableActivities:\i\}\)/,
                    replace: "(false)"
                },
                {
                    // soundboard
                    match: /\(0,\i\.\i\)\(\i\)\?\(0,\i\.jsx\)\(\i,\{channel:\i,focusProps:\i\}\):null/,
                    replace: "null"
                }
            ]
        },
        {
            // channel list: the Events row
            find: "upcoming-events-${",
            replacement: {
                match: /return(?=\(0,\i\.jsx\)\(\i\.\i,\{id:`upcoming-events-)/,
                replace: "return null;"
            }
        },
        {
            // channel list: the Server Boosts row
            find: "skill-trees-${",
            replacement: {
                match: /return(?=\(0,\i\.jsxs\)\(\i\.Fragment,\{children:\[\(0,\i\.jsx\)\(\i\.\i,\{ref:\i,className:\i\.\i,id:`skill-trees-)/,
                replace: "return null;"
            }
        },
        {
            // channel list: no divider under the (now empty) Events/Boosts section
            find: '"ChannelListSectionFooter"',
            replacement: {
                match: /(\}\(\i,\i\)&&\()1===\i\|\|/,
                replace: "$1false||"
            }
        },
        {
            // call view: our grid (squares for people, wide slots for screenshares)
            find: "tileStyle:{width:",
            replacement: {
                match: /A:function\((\i)\)\{(?=let\{className:\i,children:\i,keyExtractor:)/,
                replace: "A:function($1){return $self.grid($1);"
            }
        },
        {
            // focus view (a stream or person spotlighted): the strip of tiles under it.
            // People get square boxes, streams keep 16:9, same styling as the grid
            find: "16/9*112+8",
            replacement: {
                match: /participantTileWidth:(\i)(.{0,500}?)className:(\i\.\i),style:(\i)\?\{flexShrink:0\}:void 0,children:\(0,(\i)\.jsx\)\((\i)\.Ay,\{participant:(\i),/,
                replace: "participantTileWidth:$1$2className:$3+$self.stripClass($7),style:$self.stripStyle($7,$1,$4),children:(0,$5.jsx)($6.Ay,{participant:$7,"
            }
        },
        {
            // account popout: the Checkpoint (year in review) group, and Badges
            find: '("UserProfileAccountPopout"),',
            replacement: [
                {
                    match: /(\i)=\(0,\i\.\i\)\("UserProfileAccountPopout"\),(?=\i=\(0,\i\.\i\)\(\i=>\i\.shouldScrollToOrbsMenuItem\))/,
                    replace: "$1=false,"
                },
                {
                    match: /(\i=)(\(0,\i\.jsx\)\(\i,\{action:"PRESS_VIEW_BADGES")/,
                    replace: "$1null&&$2"
                }
            ]
        },
        {
            // account popout: the Orbs (Quests currency) row
            find: "onCloseAccountPopout:",
            replacement: {
                match: /function \i\(\i\)\{let\{popoutContainerRef:\i,scrollerRef:\i,shouldScrollIntoView:\i,onCloseAccountPopout:\i\}=\i;/,
                replace: "$&return null;"
            }
        },
        {
            // profile frames (Nitro art around profiles): no extra frame spacing...
            find: "profileFrameClassName:void 0}:",
            replacement: {
                match: /return null==\i\?\{profileFrameStyle:void 0,profileFrameClassName:void 0\}:/,
                replace: "return{profileFrameStyle:void 0,profileFrameClassName:void 0};"
            }
        },
        {
            // ...and no frame drawn
            find: ".layerData??",
            replacement: {
                match: /return 0!==\i\.length&&\i\?(?=\(0,\i\.jsx\)\(\i\.\i,\{theme:\i,children:\i=>\(0,\i\.jsx\)\(\i,\{skuId:)/,
                replace: "return false?"
            }
        },
        {
            // full profile tabs: no Board (widgets / Game Collection) or Wishlist tab,
            // so Activity comes first and is the default
            find: '"UserProfileModalV2Tabs"',
            replacement: [
                {
                    match: /\(\i\|\|\i\)&&\i\.push\(\{text:[^}]{0,60},section:\i\.\i\.WIDGETS\}\)/,
                    replace: "(false)"
                },
                {
                    match: /\(\i\|\|!\i&&\i\)&&\i\.push\(\{text:[^}]{0,60},section:\i\.\i\.WISHLIST,showNewContentDot:\i\}\)/,
                    replace: "(false)"
                }
            ]
        },
        {
            // message composer: no Gift, GIF, Sticker or Apps buttons (emoji and upload stay)
            find: '"ChannelTextAreaButtons"',
            replacement: {
                match: /\i\.push\(\(0,\i\.jsx\)\(\i(?:\.\i)?,\{[^{}]{0,60}\},"(?:gift|gif|sticker|appLauncher)"\)\)/g,
                replace: "(false)"
            }
        },
        {
            // voice member list: the "Invite to Voice" row
            find: '"voice-invite-suggestions-button")',
            replacement: {
                match: /\i&&\i\.push\(\(0,\i\.jsx\)\(\i\.\i,\{channel:\i,onClose:\i\},"voice-invite-suggestions-button"\)\)/,
                replace: "(false)"
            }
        }
    ],

    stripClass(p: any) {
        return isStream(p) ? " cinder-tile cinder-stream" : " cinder-tile cinder-person";
    },
    stripStyle(p: any, tileWidth: number, ownCamera: boolean) {
        if (isStream(p) || ownCamera) return ownCamera ? { flexShrink: 0 } : undefined;
        const side = Math.round(tileWidth * 9 / 16);
        return { width: side, height: side, flexShrink: 0 };
    },

    grid(props: any) {
        return React.createElement(SafeCallGrid, props);
    },

    async reload() {
        try {
            if (!baseRamp("neutral").some(l => !isNaN(l))) {   // Discord's styles not loaded yet
                setTimeout(() => this.reload(), 1000);
                return;
            }
            const { theme, fonts } = await Native.readTheme();
            if (!el) {
                el = document.createElement("style");
                el.id = "cinder-theme";
            }
            const t = JSON.parse(theme);
            // a theme with glass wants a see-through window (takes effect on the next
            // launch); the CSS goes translucent only once this window really is one
            if (t.glass && !Settings.transparent) Settings.transparent = true;
            el.textContent = css(t, JSON.parse(fonts), !!t.glass && await Native.glassActive());
            document.head.appendChild(el);   // last in <head>, after Discord's own sheets
        } catch (e) {
            console.error("[Cinder] theme failed", e);
        }
    },

    start() {
        this.reload();
        if (UserProfileStore && !origGetUserProfile) {
            origGetUserProfile = UserProfileStore.getUserProfile;
            UserProfileStore.getUserProfile = function (...a: any[]) {
                return leanProfile(origGetUserProfile!.apply(this, a));
            };
        }
        Native.watchTheme();
        if (UserProfileStore && !origGetWishlistIds) {
            origGetWishlistIds = UserProfileStore.getWishlistIds;
            if (origGetWishlistIds) UserProfileStore.getWishlistIds = () => [];
        }
        startBridge(json => Native.publish(json));
        // call tiles load small avatars (made for a small circle); in our full-square
        // tiles ask Discord's CDN for a sharp one instead
        avatarObserver = new MutationObserver(muts => {
            for (const m of muts) for (const n of m.addedNodes) {
                if (!(n instanceof Element)) continue;
                const imgs = n.matches(".cinder-person img") ? [n] : n.querySelectorAll(".cinder-person img");
                imgs.forEach(sharpen);
            }
        });
        avatarObserver.observe(document.body, { childList: true, subtree: true });
    },

    command,

    stop() {
        stopBridge();
        if (origGetWishlistIds) {
            UserProfileStore.getWishlistIds = origGetWishlistIds;
            origGetWishlistIds = null;
        }
        avatarObserver?.disconnect();
        if (origGetUserProfile) {
            UserProfileStore.getUserProfile = origGetUserProfile;
            origGetUserProfile = null;
        }
        el?.remove();
        el = null;
    },
});
