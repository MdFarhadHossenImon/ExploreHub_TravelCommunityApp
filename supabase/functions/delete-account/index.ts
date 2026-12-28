import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

// Deletes the signed-in user's account and their uploaded files. Required by Google Play and the App Store.
// The caller can only ever delete themselves: the user id comes from their own token.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);

  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "not signed in" }, 401);

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data, error } = await admin.auth.getUser(token);
  if (error || !data.user) return json({ error: "invalid session" }, 401);
  const uid = data.user.id;

  // Files in one folder. With `prefix`, only files whose name starts with it. Returns an error message or null.
  async function clear(bucket: string, folder: string, prefix = ""): Promise<string | null> {
    while (true) {
      const { data: files, error: listErr } = await admin.storage.from(bucket).list(folder, { limit: 1000, search: prefix });
      if (listErr) return listErr.message;
      const mine = (files ?? []).filter((f) => f.id && f.name.startsWith(prefix));
      if (mine.length === 0) return null;
      const { error: rmErr } = await admin.storage.from(bucket).remove(mine.map((f) => `${folder}/${f.name}`));
      if (rmErr) return rmErr.message;
      if ((files ?? []).length < 1000) return null;
    }
  }

  // Remove the user's files first; a user who still owns storage objects cannot be deleted.
  for (const bucket of ["avatars", "post-media", "guide-docs", "feedback-media"]) {
    const err = await clear(bucket, uid);
    if (err) return json({ error: err }, 500);
  }
  // Chat photos live in one folder per conversation, named "<sender id>...".
  const { data: chats, error: chatErr } = await admin.from("conversation_members").select("conversation_id").eq("user_id", uid);
  if (chatErr) return json({ error: chatErr.message }, 500);
  for (const c of chats ?? []) {
    const err = await clear("chat-media", c.conversation_id, uid);
    if (err) return json({ error: err }, 500);
  }

  // An agency approved by this user keeps its approval, without the name of who approved it.
  await admin.from("agencies").update({ reviewed_by: null }).eq("reviewed_by", uid);

  const { error: delErr } = await admin.auth.admin.deleteUser(uid);
  if (delErr) return json({ error: delErr.message }, 500);
  return json({ deleted: true });
});
