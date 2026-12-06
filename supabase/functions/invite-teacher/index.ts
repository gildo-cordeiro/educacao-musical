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

const emailError =
  'Não foi possível enviar o e-mail do convite. Confira o envio de e-mails (SMTP) no Supabase e tente de novo.';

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
  const alreadyConfirmed = inviteError?.code === 'email_exists';
  if (inviteError && !alreadyConfirmed) {
    if (inviteError.status === 429) throw new UserError('Muitos convites seguidos. Espere um pouco e tente de novo.');
    // Auth reports SMTP failures (wrong login, unverified sender) only by this message, with no code.
    if (/sending invite email/i.test(inviteError.message)) {
      console.error('invite:', inviteError.message);
      throw new UserError(emailError);
    }
    throw new Error(`invite: ${inviteError.code} ${inviteError.message}`);
  }

  if (invited?.user) {
    // A resent invite keeps the existing user's metadata, so the password screen must be asked for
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
  // (the "Reset password" e-mail) back to the password screen. One with a password, such as the
  // owner who also teaches, is just linked.
  let sent = !alreadyConfirmed;
  if (alreadyConfirmed) {
    const { data: logins, error } = await asCaller.rpc('teacher_emails');
    if (error) throw databaseError(error);
    if (logins.some((l: { teacher_id: number; invite_pending: boolean }) => l.teacher_id === teacherId && l.invite_pending)) {
      const { error: resetError } = await asCaller.auth.resetPasswordForEmail(email, { redirectTo });
      if (resetError) {
        console.error('reset:', resetError.message);
        throw new UserError(emailError);
      }
      sent = true;
    }
  }

  // A previous invite to a mistyped address is dropped, so it can't be accepted later.
  const newUserId = invited?.user?.id;
  if (previousUserId && previousUserId !== newUserId) {
    const { data: previous, error: getError } = await admin.auth.admin.getUserById(previousUserId);
    if (getError) console.error('previous invite:', getError.message);
    if (previous?.user && !previous.user.email_confirmed_at) {
      const { error } = await admin.auth.admin.deleteUser(previousUserId);
      if (error) console.error('previous invite:', error.message);
    }
  }

  return reply({ invited: sent });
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
