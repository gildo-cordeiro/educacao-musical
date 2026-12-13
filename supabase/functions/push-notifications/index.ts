// Web Push for the app installed from the browser, such as the owner's iPhone (issue #32, ADR 0030).
// - 'public-key' (any logged-in user): the school's VAPID public key, created here on first use.
// - 'daily' (the daily-summary workflow, with the secret key): sends what daily_notifications() returns.
// What to send and to whom is decided in SQL; this function only holds the keys and talks to the push services.
import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';
import * as webpush from 'jsr:@negrel/webpush@0.5.0';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type, x-role',
};

// Push services (Apple's included) refuse messages without a contact; the site's address is one.
const contact = 'https://educacao-musical.pages.dev';

function reply(body: unknown, status = 200) {
  return Response.json(body, { status, headers: corsHeaders });
}

function keysOf(dictionary: string, legacy: string): string[] {
  const keys = Object.values(JSON.parse(Deno.env.get(dictionary) ?? '{}')) as string[];
  const old = Deno.env.get(legacy);
  return old ? [...keys, old] : keys;
}

function apiKey(dictionary: string, legacy: string): string {
  const key = keysOf(dictionary, legacy)[0];
  if (!key) throw new Error(`Missing ${dictionary} / ${legacy}`);
  return key;
}

const url = Deno.env.get('SUPABASE_URL')!;
const clientOptions = { auth: { persistSession: false, autoRefreshToken: false } };

function adminClient() {
  return createClient(url, apiKey('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY'), clientOptions);
}

type StoredKeys = { public_key: string; private_jwk: JsonWebKey; public_jwk: JsonWebKey };

async function storedKeys(admin: SupabaseClient): Promise<StoredKeys> {
  const read = () => admin.from('push_keys').select('public_key, private_jwk, public_jwk').maybeSingle();
  const { data, error } = await read();
  if (error) throw new Error(`push_keys: ${error.message}`);
  if (data) return data;

  const pair = await webpush.generateVapidKeys({ extractable: true });
  const exported = await webpush.exportVapidKeys(pair);
  // Two first calls at once: the second insert is ignored and both read the same row.
  const { error: insertError } = await admin.from('push_keys').upsert(
    {
      id: 1,
      public_key: await webpush.exportApplicationServerKey(pair),
      private_jwk: exported.privateKey,
      public_jwk: exported.publicKey,
    },
    { onConflict: 'id', ignoreDuplicates: true },
  );
  if (insertError) throw new Error(`push_keys insert: ${insertError.message}`);
  const { data: created, error: rereadError } = await read();
  if (rereadError || !created) throw new Error(`push_keys reread: ${rereadError?.message}`);
  return created;
}

async function publicKey(req: Request) {
  const asCaller = createClient(url, apiKey('SUPABASE_PUBLISHABLE_KEYS', 'SUPABASE_ANON_KEY'), {
    ...clientOptions,
    global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } },
  });
  // Only a logged-in user may call vapid_public_key(), so this is also the login check.
  const { data, error } = await asCaller.rpc('vapid_public_key');
  if (error) return reply({ error: 'Entre no app para ativar as notificações.' }, 401);
  return reply({ public_key: data ?? (await storedKeys(adminClient())).public_key });
}

async function sendDaily() {
  const admin = adminClient();
  const { data: notifications, error } = await admin.rpc('daily_notifications');
  if (error) throw new Error(`daily_notifications: ${error.message}`);
  if (!notifications?.length) return reply({ sent: 0, removed: 0 });

  const keys = await storedKeys(admin);
  const server = await webpush.ApplicationServer.new({
    contactInformation: contact,
    vapidKeys: await webpush.importVapidKeys({ publicKey: keys.public_jwk, privateKey: keys.private_jwk }),
  });

  let sent = 0;
  let removed = 0;
  for (const n of notifications as { user_id: string; title: string; body: string }[]) {
    const { data: subscriptions, error: subError } = await admin
      .from('push_subscriptions').select('id, endpoint, p256dh, auth').eq('user_id', n.user_id);
    if (subError) throw new Error(`push_subscriptions: ${subError.message}`);
    for (const s of subscriptions ?? []) {
      try {
        await server.subscribe({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } })
          .pushTextMessage(JSON.stringify({ title: n.title, body: n.body }), { ttl: 12 * 60 * 60 });
        sent++;
      } catch (e) {
        // The user turned notifications off or removed the app: forget that browser.
        if (e instanceof webpush.PushMessageError && e.isGone()) {
          await admin.from('push_subscriptions').delete().eq('id', s.id);
          removed++;
        } else {
          console.error(`push to subscription ${s.id}:`, String(e));
        }
      }
    }
  }
  return reply({ sent, removed });
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  try {
    const { action } = await req.json().catch(() => ({}));
    if (action === 'public-key') return await publicKey(req);
    if (action === 'daily') {
      const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer /, '');
      const allowed = keysOf('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY');
      if (!token || !allowed.includes(token)) return reply({ error: 'forbidden' }, 403);
      return await sendDaily();
    }
    return reply({ error: 'unknown action' }, 400);
  } catch (e) {
    console.error(e);
    return reply({ error: 'Não foi possível concluir. Tente de novo em alguns minutos.' }, 500);
  }
});
