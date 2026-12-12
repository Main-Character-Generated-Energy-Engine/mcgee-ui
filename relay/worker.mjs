import { handleNarration } from "./narration.mjs";
import { handleSpeech } from "./speech.mjs";

export default {
  async fetch(request, env) {
    const path = new URL(request.url).pathname;
    if (path !== "/api/narration/responses" && path !== "/api/speech") {
      return new Response(null, { status: 404 });
    }
    if (request.method === "POST") {
      const ip = request.headers.get("X-McGee-Client-IP");
      if (!ip) return new Response(null, { status: 400 });
      const { success } = await env.REQUEST_LIMITER.limit({ key: path + ":" + ip });
      if (!success) {
        return Response.json({ error: "Too many requests." }, {
          status: 429, headers: { "Retry-After": "60", "Cache-Control": "no-store" },
        });
      }
    }
    return path === "/api/speech"
      ? handleSpeech(request, { apiKey: env.FISH_AUDIO_API_KEY })
      : handleNarration(request, { apiKey: env.OPENAI_API_KEY });
  },
};
