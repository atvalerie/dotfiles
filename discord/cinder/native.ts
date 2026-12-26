/*
 * Main-process side of Cinder: reads the desktop palette from ~/dotfiles/theme and
 * tells the renderer when it changes, so switching schemes re-themes Discord live.
 */

import { IpcMainInvokeEvent } from "electron";
import { readFileSync, watch } from "fs";
import { homedir } from "os";
import { join } from "path";

const dir = join(homedir(), "dotfiles", "theme");

export function readTheme(_: IpcMainInvokeEvent) {
    return {
        theme: readFileSync(join(dir, "current.json"), "utf8"),
        fonts: readFileSync(join(dir, "fonts.json"), "utf8"),
    };
}

let watching = false;
export function watchTheme(e: IpcMainInvokeEvent) {
    if (watching) return;
    watching = true;
    let timer: ReturnType<typeof setTimeout> | undefined;
    watch(dir, () => {
        clearTimeout(timer);
        timer = setTimeout(() => e.sender.executeJavaScript("Vencord.Plugins.plugins.Cinder.reload()").catch(() => {}), 250);
    });
}

/*
 * The desktop bridge: the renderer publishes a JSON snapshot of Discord's state, this
 * serves it on a unix socket ($XDG_RUNTIME_DIR/cinder-discord.sock, owner only). Each
 * client gets the latest snapshot on connect and every change after, one per line;
 * lines it writes are commands, passed to the renderer.
 */
import type { WebContents } from "electron";
import { chmodSync, unlinkSync } from "fs";
import { createServer, Server, Socket } from "net";

const sockPath = join(process.env.XDG_RUNTIME_DIR || `/run/user/${process.getuid?.() ?? 1000}`, "cinder-discord.sock");
let server: Server | null = null;
const clients = new Set<Socket>();
let latest = "";
let renderer: WebContents | null = null;

function serve() {
    if (server) return;
    try { unlinkSync(sockPath); } catch { }
    server = createServer(s => {
        clients.add(s);
        if (latest) s.write(latest + "\n");
        let buf = "";
        s.setEncoding("utf8");
        s.on("data", (d: string) => {
            buf += d;
            if (buf.length > 65536) { s.destroy(); return; }
            let i: number;
            while ((i = buf.indexOf("\n")) >= 0) {
                const line = buf.slice(0, i).trim();
                buf = buf.slice(i + 1);
                if (line && renderer && !renderer.isDestroyed())
                    renderer.executeJavaScript(`Vencord.Plugins.plugins.Cinder.command(${JSON.stringify(line)})`).catch(() => { });
            }
        });
        const drop = () => clients.delete(s);
        s.on("close", drop);
        s.on("error", drop);
    });
    server.on("error", e => console.error("[Cinder] bridge socket", e));
    server.listen(sockPath, () => { try { chmodSync(sockPath, 0o600); } catch { } });
    process.on("exit", () => { try { unlinkSync(sockPath); } catch { } });
}

export function publish(e: IpcMainInvokeEvent, json: string) {
    renderer = e.sender;
    serve();
    if (json === latest) return;
    latest = json;
    for (const c of clients) c.write(json + "\n");
}

/*
 * Glass: whether this Discord window was created transparent (Vencord's "transparent"
 * setting, read by its patcher when the window is made). Read once here at startup,
 * so the renderer only goes translucent when the window really is.
 */
const glassAtLaunch = (() => {
    try {
        const p = join(process.env.VENCORD_USER_DATA_DIR || join(homedir(), ".config", "Vencord"), "settings", "settings.json");
        return !!JSON.parse(readFileSync(p, "utf8")).transparent;
    } catch { return false; }
})();
export function glassActive(_: IpcMainInvokeEvent) {
    return glassAtLaunch;
}
