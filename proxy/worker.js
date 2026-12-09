// FishOn vision proxy — Cloudflare Worker
// Holds the Anthropic key server-side so it never ships in the app binary.
// Secrets (set with `wrangler secret put`): ANTHROPIC_API_KEY, FISHON_APP_SECRET
// Swap MODEL here anytime without rebuilding the app.

const MODEL = "claude-sonnet-4-6";
const MAX_TOKENS = 300;

export default {
  async fetch(request, env) {
    if (request.method !== "POST") return j({ error: "method_not_allowed" }, 405);
    if (request.headers.get("X-FishOn-Key") !== env.FISHON_APP_SECRET) {
      return j({ error: "unauthorized" }, 401);
    }

    let p;
    try { p = await request.json(); } catch { return j({ error: "bad_json" }, 400); }

    const image = p.image_base64;
    if (!image) return j({ error: "missing_image" }, 400);
    const mediaType = p.media_type || "image/jpeg";
    const species = typeof p.species === "string" ? p.species.slice(0, 60) : "fish";
    const hatch = Number(p.hatch_width_in) || 28;

    const prompt =
      `This is a photo of a ${species} laid alongside a boat floor hatch. ` +
      `The hatch width visible in the photo is ${hatch} inches. Using the hatch as your ` +
      `scale reference, estimate the total length of the fish from tip of jaw to fork of tail ` +
      `in inches. Return ONLY a JSON object: ` +
      `{"length_in": 28.5, "confidence": "high|medium|low", "notes": "brief note"}. No other text.`;

    const body = {
      model: MODEL,
      max_tokens: MAX_TOKENS,
      messages: [{
        role: "user",
        content: [
          { type: "image", source: { type: "base64", media_type: mediaType, data: image } },
          { type: "text", text: prompt }
        ]
      }]
    };

    const upstream = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: {
        "content-type": "application/json",
        "x-api-key": env.ANTHROPIC_API_KEY,
        "anthropic-version": "2023-06-01"
      },
      body: JSON.stringify(body)
    });

    // Pass Anthropic's response straight back; the app already parses this shape.
    return new Response(await upstream.text(), {
      status: upstream.status,
      headers: { "content-type": "application/json" }
    });
  }
};

function j(obj, status) {
  return new Response(JSON.stringify(obj), { status, headers: { "content-type": "application/json" } });
}
