// translate: free, keyless text translation for the voice translator.
// Tries MyMemory, then Google's public web endpoint. Body: { text, from, to } -> { text }.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...cors, "Content-Type": "application/json" } });
const CODE = /^[a-z]{2,3}(-[A-Za-z]{2,4})?$/;

async function myMemory(text: string, from: string, to: string): Promise<string | null> {
  const u = `https://api.mymemory.translated.net/get?q=${encodeURIComponent(text)}&langpair=${from}|${to}`;
  const r = await fetch(u, { signal: AbortSignal.timeout(8000) });
  if (!r.ok) return null;
  const d = await r.json();
  const out = d?.responseData?.translatedText;
  if (Number(d?.responseStatus) !== 200 || typeof out !== "string" || out.includes("MYMEMORY WARNING")) return null;
  return out;
}

async function google(text: string, from: string, to: string): Promise<string | null> {
  const u = `https://translate.googleapis.com/translate_a/single?client=gtx&dt=t&sl=${from}&tl=${to}&q=${encodeURIComponent(text)}`;
  const r = await fetch(u, { signal: AbortSignal.timeout(8000) });
  if (!r.ok) return null;
  const d = await r.json();
  if (!Array.isArray(d?.[0])) return null;
  return d[0].map((p: unknown[]) => (typeof p?.[0] === "string" ? p[0] : "")).join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const { text, from, to } = await req.json();
    if (typeof text !== "string" || !text.trim() || text.length > 500) return json({ error: "text must be 1-500 characters" }, 400);
    if (!CODE.test(String(from)) || !CODE.test(String(to))) return json({ error: "bad language code" }, 400);
    for (const f of [myMemory, google]) {
      try {
        const out = await f(text.trim(), from, to);
        if (out && out.trim()) return json({ text: out.trim() });
      } catch (_) { /* next */ }
    }
    return json({ error: "translation unavailable" }, 502);
  } catch (_) {
    return json({ error: "bad request" }, 400);
  }
});
