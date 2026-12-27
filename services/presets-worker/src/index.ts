import { callback, devLogin, login, logout, me } from "./auth";
import { listAuthors } from "./authors";
import { deleteComment, deletePluginComment, listComments, listPluginComments, postComment, postPluginComment } from "./comments";
import { runCron } from "./cron";
import type { Env } from "./env";
import { ApiError } from "./errors";
import { listExplore } from "./explore";
import type { Ctx } from "./http";
import { corsHeaders, errorResponse, json } from "./http";
import { bookmark, listPluginStats, recordPluginDownload, unbookmark } from "./plugins";
import { deletePreset, getPreset, like, listFresh, listPresets, listTags, recordDownload, report, setBanned, setHidden, unlike } from "./presets";
import { contentTypeFor, readDevFile } from "./storage";
import { uploadPreset } from "./upload";

type Handler = (ctx: Ctx) => Promise<Response>;

const ID = "([a-z0-9]{6,32})";
const PLUGIN_ID = "(?=[^/]{3,64}/)([a-z0-9-]+(?:\\.[a-z0-9-]+)+)";

const routes: [string, RegExp, Handler][] = [
  ["GET", /^\/v1\/presets$/, listPresets],
  ["POST", /^\/v1\/presets$/, uploadPreset],
  ["GET", /^\/v1\/tags$/, listTags],
  ["GET", /^\/v1\/fresh$/, listFresh],
  ["GET", /^\/v1\/explore$/, listExplore],
  ["GET", /^\/v1\/authors$/, listAuthors],
  ["GET", new RegExp(`^/v1/presets/${ID}$`), getPreset],
  ["DELETE", new RegExp(`^/v1/presets/${ID}$`), deletePreset],
  ["POST", new RegExp(`^/v1/presets/${ID}/download$`), recordDownload],
  ["PUT", new RegExp(`^/v1/presets/${ID}/like$`), like],
  ["DELETE", new RegExp(`^/v1/presets/${ID}/like$`), unlike],
  ["POST", new RegExp(`^/v1/presets/${ID}/report$`), report],
  ["GET", new RegExp(`^/v1/presets/${ID}/comments$`), listComments],
  ["POST", new RegExp(`^/v1/presets/${ID}/comments$`), postComment],
  ["DELETE", new RegExp(`^/v1/presets/${ID}/comments/([0-9]{1,15})$`), deleteComment],
  ["GET", /^\/v1\/plugins$/, listPluginStats],
  ["POST", new RegExp(`^/v1/plugins/${PLUGIN_ID}/download$`), recordPluginDownload],
  ["PUT", new RegExp(`^/v1/plugins/${PLUGIN_ID}/bookmark$`), bookmark],
  ["DELETE", new RegExp(`^/v1/plugins/${PLUGIN_ID}/bookmark$`), unbookmark],
  ["GET", new RegExp(`^/v1/plugins/${PLUGIN_ID}/comments$`), listPluginComments],
  ["POST", new RegExp(`^/v1/plugins/${PLUGIN_ID}/comments$`), postPluginComment],
  ["DELETE", new RegExp(`^/v1/plugins/${PLUGIN_ID}/comments/([0-9]{1,15})$`), deletePluginComment],
  ["GET", /^\/v1\/me$/, me],
  ["GET", /^\/v1\/auth\/login$/, login],
  ["GET", /^\/v1\/auth\/callback$/, callback],
  ["POST", /^\/v1\/auth\/logout$/, logout],
  ["GET", /^\/v1\/auth\/dev-login$/, devLogin],
  ["POST", new RegExp(`^/v1/admin/presets/${ID}/hide$`), (c) => setHidden(c, true)],
  ["POST", new RegExp(`^/v1/admin/presets/${ID}/unhide$`), (c) => setHidden(c, false)],
  ["POST", /^\/v1\/admin\/users\/([A-Za-z0-9-]{1,39})\/ban$/, (c) => setBanned(c, true)],
  ["POST", /^\/v1\/admin\/users\/([A-Za-z0-9-]{1,39})\/unban$/, (c) => setBanned(c, false)],
];

async function devFile(env: Env, path: string): Promise<Response> {
  if (env.ENVIRONMENT !== "dev" || !env.DEV_FILES) throw new ApiError(404, "not_found", "Not found.");
  const data = await readDevFile(env.DEV_FILES, path);
  if (!data) throw new ApiError(404, "not_found", "Not found.");
  return new Response(data, { headers: { "Content-Type": contentTypeFor(path), "Cache-Control": "public, max-age=60" } });
}

async function route(req: Request, env: Env, ec: ExecutionContext): Promise<Response> {
  const url = new URL(req.url);
  if (url.pathname === "/" || url.pathname === "/v1") return json({ ok: true, service: "serpantinum-presets" });
  if (req.method === "GET" && url.pathname.startsWith("/dev-files/")) {
    return devFile(env, decodeURIComponent(url.pathname.slice("/dev-files/".length)));
  }
  for (const [method, pattern, handler] of routes) {
    if (method !== req.method) continue;
    const match = url.pathname.match(pattern);
    if (!match) continue;
    const params: Record<string, string> = { id: match[1], login: match[1], comment: match[2] };
    return handler({ req, url, env, ec, params });
  }
  throw new ApiError(404, "not_found", "Not found.");
}

export default {
  async fetch(req: Request, env: Env, ec: ExecutionContext): Promise<Response> {
    const cors = corsHeaders(env, req.headers.get("Origin"));
    if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
    let response: Response;
    try {
      response = await route(req, env, ec);
    } catch (error) {
      if (error instanceof ApiError) {
        response = errorResponse(error);
      } else {
        console.error(error instanceof Error ? (error.stack ?? error.message) : String(error));
        response = json({ error: "internal", message: "Internal error." }, 500);
      }
    }
    const out = new Response(response.body, response);
    for (const [key, value] of Object.entries(cors)) {
      if (key.toLowerCase() === "vary" && out.headers.has("Vary")) {
        const existing = out.headers.get("Vary")!;
        if (!existing.toLowerCase().includes(value.toLowerCase())) out.headers.set("Vary", `${existing}, ${value}`);
      } else {
        out.headers.set(key, value);
      }
    }
    return out;
  },

  async scheduled(_event: ScheduledController, env: Env, ec: ExecutionContext): Promise<void> {
    ec.waitUntil(runCron(env));
  },
} satisfies ExportedHandler<Env>;
