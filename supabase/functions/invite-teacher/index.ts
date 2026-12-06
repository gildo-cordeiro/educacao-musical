// Creates a teacher's login, links it to the teacher and returns a one-time invite link that the
// owner sends by WhatsApp (issue #34, ADR 0015). No e-mail is sent.
// The secret key never leaves this function; who may invite is decided by the database,
// through check_teacher_invite and link_teacher_login called with the caller's own token.
import { createClient } from 'npm:@supabase/supabase-js@2';

// The link opens the Android app, which asks the teacher for a password.
// It must be in Supabase's Auth > URL Configuration > Redirect URLs (docs/edge-functions.md).
const redirectTo = 'educacaomusical://convite';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

const genericError = 'Não foi possível criar o convite. Tente de novo em alguns minutos.';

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

  // Creates the login, or makes a new link for an address invited before and never accepted.
  const { data: invited, error: inviteError } = await admin.auth.admin.generateLink({
    type: 'invite',
    email,
    options: { redirectTo, data: { name: teacherName, needs_password: true } },
  });
  const alreadyConfirmed = inviteError?.code === 'email_exists';
  if (inviteError && !alreadyConfirmed) throw new Error(`invite: ${inviteError.code} ${inviteError.message}`);

  let link = invited?.properties?.action_link ?? null;
  if (invited?.user) {
    // A new link for an existing user keeps its metadata, so the password screen must be asked for
    // again: the account may come from an old dashboard login or a sign-up by someone else.
    const { error } = await admin.auth.admin.updateUserById(invited.user.id, {
      user_metadata: { ...invited.user.user_metadata, needs_password: true },
    });
    if (error) throw new Error(`metadata: ${error.message}`);
  }

  const { error: linkError } = await asCaller.rpc('link_teacher_login', {
    p_teacher_id: teacherId,
    p_email: email,
  });
  if (linkError) throw databaseError(linkError);

  // Confirmed already. One who opened the invite but never created a password gets a login link
  // back to the password screen. One with a password, such as the owner who also teaches, is just linked.
  if (alreadyConfirmed) {
    const { data: logins, error } = await asCaller.rpc('teacher_emails');
    if (error) throw databaseError(error);
    const pending = logins.some(
      (l: { teacher_id: number; invite_pending: boolean }) => l.teacher_id === teacherId && l.invite_pending,
    );
    if (pending) {
      const { data: recovery, error: recoveryError } = await admin.auth.admin.generateLink({
        type: 'recovery',
        email,
        options: { redirectTo },
      });
      if (recoveryError) throw new Error(`recovery: ${recoveryError.message}`);
      link = recovery.properties.action_link;
    }
  }

  // A previous invite to a mistyped address is dropped, so its link can't be used later.
  const newUserId = invited?.user?.id;
  if (previousUserId && previousUserId !== newUserId) {
    const { data: previous, error: getError } = await admin.auth.admin.getUserById(previousUserId);
    if (getError) console.error('previous invite:', getError.message);
    if (previous?.user && !previous.user.email_confirmed_at) {
      const { error } = await admin.auth.admin.deleteUser(previousUserId);
      if (error) console.error('previous invite:', error.message);
    }
  }

  // Only the owner gets here (check_teacher_invite), and the link is a one-time login for the teacher.
  return reply({ link });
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
