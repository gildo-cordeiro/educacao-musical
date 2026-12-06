// Creates a teacher's login by e-mail invite and links it to the teacher (issue #34, ADR 0015).
// The secret key never leaves this function; who may invite is decided by the database,
// through check_teacher_invite and link_teacher_login called with the caller's own token.
import { createClient } from 'npm:@supabase/supabase-js@2';

// The invite e-mail's link opens the Android app, which asks the teacher for a password.
// It must be in Supabase's Auth > URL Configuration > Redirect URLs (docs/edge-functions.md).
const redirectTo = 'educacaomusical://convite';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

const genericError = 'Não foi possível enviar o convite. Tente de novo em alguns minutos.';

class UserError extends Error {}

function reply(body: unknown, status = 200) {
  return Response.json(body, { status, headers: corsHeaders });
}

// Projects on the new API keys get JSON dictionaries; older ones get the legacy single keys.
function apiKey(dictionary: string, legacy: string): string {
  const keys = JSON.parse(Deno.env.get(dictionary) ?? '{}');
  const key = keys.default ?? Deno.env.get(legacy);
  if (!key) throw new Error(`Missing ${dictionary} / ${legacy}`);
  return key;
}

// Our own SQL raises P0001 with messages already in Portuguese.
function databaseError(error: { code?: string; message: string }): Error {
  return error.code === 'P0001' ? new UserError(error.message) : new Error(error.message);
}

async function invite(req: Request) {
  const { teacher_id: teacherId, email: rawEmail } = await req.json().catch(() => ({}));
  const email = String(rawEmail ?? '').trim().toLowerCase();
  if (!Number.isInteger(teacherId) || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
    throw new UserError('Informe um e-mail válido.');
  }

  const url = Deno.env.get('SUPABASE_URL')!;
  const options = { auth: { persistSession: false, autoRefreshToken: false } };
  const asCaller = createClient(url, apiKey('SUPABASE_PUBLISHABLE_KEYS', 'SUPABASE_ANON_KEY'), {
    ...options,
    global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } },
  });
  const admin = createClient(url, apiKey('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY'), options);

  const { data: rows, error: checkError } = await asCaller.rpc('check_teacher_invite', {
    p_teacher_id: teacherId,
    p_email: email,
  });
  if (checkError) throw databaseError(checkError);
  const { teacher_name: teacherName, current_profile_id: previousUserId } = rows[0];

  // Sends the e-mail again if this address was invited before and never accepted.
  const { data: invited, error: inviteError } = await admin.auth.admin.inviteUserByEmail(email, {
    redirectTo,
    data: { name: teacherName, needs_password: true },
  });
  // An address that already has a working login (the owner who also teaches, a login made
  // in the dashboard before invites existed) is linked as it is, with no e-mail.
  const alreadyRegistered = inviteError?.code === 'email_exists';
  if (inviteError && !alreadyRegistered) {
    if (inviteError.status === 429) throw new UserError('Muitos convites seguidos. Espere um pouco e tente de novo.');
    throw new Error(`invite: ${inviteError.code} ${inviteError.message}`);
  }

  const { error: linkError } = await asCaller.rpc('link_teacher_login', {
    p_teacher_id: teacherId,
    p_email: email,
  });
  if (linkError) throw databaseError(linkError);

  // A previous invite to a mistyped address is dropped, so it can't be accepted later.
  const newUserId = invited?.user?.id;
  if (previousUserId && previousUserId !== newUserId) {
    const { data: previous } = await admin.auth.admin.getUserById(previousUserId);
    if (previous?.user && !previous.user.email_confirmed_at) {
      await admin.auth.admin.deleteUser(previousUserId);
    }
  }

  return reply({ invited: !alreadyRegistered });
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  try {
    return await invite(req);
  } catch (e) {
    if (e instanceof UserError) return reply({ error: e.message }, 400);
    console.error(e);
    return reply({ error: genericError }, 500);
  }
});
