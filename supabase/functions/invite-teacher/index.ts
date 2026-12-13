// Creates a teacher's login, links it to the teacher and returns a one-time invite code that the
// owner sends by WhatsApp; the teacher types it in the app (issue #34, ADR 0015). No e-mail is sent.
// A code and not Supabase's verify link: chat apps open links to preview them, which uses the link up.
// The secret key never leaves this function; who may invite is decided by the database,
// through check_teacher_invite and link_teacher_login called with the caller's own token.
import { createClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type, x-role',
};

const genericError = 'Não foi possível criar o convite. Tente de novo em alguns minutos.';

// Teachers log in with their phone as '<digits>@tel.invalid' (lib/domain/phone.dart).
const phoneLoginDomain = '@tel.invalid';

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
  const { teacher_id: teacherId, email: rawEmail, reset } = await req.json().catch(() => ({}));
  const email = String(rawEmail ?? '').trim().toLowerCase();
  if (!Number.isInteger(teacherId) || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
    throw new UserError('Informe o celular com DDD.');
  }

  const url = Deno.env.get('SUPABASE_URL')!;
  const options = { auth: { persistSession: false, autoRefreshToken: false } };
  const asCaller = createClient(url, apiKey('SUPABASE_PUBLISHABLE_KEYS', 'SUPABASE_ANON_KEY'), {
    ...options,
    global: {
      headers: { Authorization: req.headers.get('Authorization') ?? '', 'X-Role': req.headers.get('X-Role') ?? '' },
    },
  });
  const admin = createClient(url, apiKey('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY'), options);

  const { data: rows, error: checkError } = await asCaller.rpc('check_teacher_invite', {
    p_teacher_id: teacherId,
    p_email: email,
  });
  if (checkError) throw databaseError(checkError);
  const { teacher_name: teacherName, current_profile_id: previousUserId } = rows[0];

  const previous = previousUserId ? (await admin.auth.admin.getUserById(previousUserId)).data?.user : null;

  // A teacher who already logs in and changed phone keeps the same login and password, with the new
  // phone. A new login instead would leave the old one working with the old number.
  if (previous?.email_confirmed_at && previous.email?.endsWith(phoneLoginDomain) && previous.email !== email) {
    const { error } = await admin.auth.admin.updateUserById(previous.id, { email, email_confirm: true });
    if (error?.code === 'email_exists') throw new UserError('Esse celular já tem um login no app.');
    if (error) throw new Error(`phone change: ${error.message}`);
    if (previous.user_metadata?.needs_password !== true) return reply({ code: null, phone_changed: true });
    // Used the code but never created a password: send a new code for the new phone.
    const { data: recovery, error: recoveryError } = await admin.auth.admin.generateLink({ type: 'recovery', email });
    if (recoveryError) throw new Error(`recovery: ${recoveryError.message}`);
    return reply({ code: recovery.properties.email_otp });
  }

  // Creates the login, or makes a new code for an address invited before and never accepted.
  const { data: invited, error: inviteError } = await admin.auth.admin.generateLink({
    type: 'invite',
    email,
    options: { data: { name: teacherName, needs_password: true } },
  });
  const alreadyConfirmed = inviteError?.code === 'email_exists';
  if (inviteError && !alreadyConfirmed) throw new Error(`invite: ${inviteError.code} ${inviteError.message}`);

  let code = invited?.properties?.email_otp ?? null;
  if (invited?.user) {
    // A new code for an existing user keeps its metadata, so the password screen must be asked for
    // again: the account may come from an old dashboard login or a sign-up by someone else.
    const { error } = await admin.auth.admin.updateUserById(invited.user.id, {
      user_metadata: { ...invited.user.user_metadata, needs_password: true },
    });
    if (error) throw new Error(`metadata: ${error.message}`);
  }

  const resetOwnLogin = reset === true && previous?.email === email;
  if (!resetOwnLogin) {
    const { error: linkError } = await asCaller.rpc('link_teacher_login', {
      p_teacher_id: teacherId,
      p_email: email,
    });
    if (linkError) throw databaseError(linkError);
  }

  // Confirmed already. One who used the invite but never created a password gets a recovery code,
  // which leads back to the password screen. One with a password, such as the owner who also teaches, is just linked.
  if (alreadyConfirmed) {
    const { data: logins, error } = await asCaller.rpc('teacher_emails');
    if (error) throw databaseError(error);
    const pending = logins.some(
      (l: { teacher_id: number; invite_pending: boolean }) => l.teacher_id === teacherId && l.invite_pending,
    );
    if (pending) {
      const { data: recovery, error: recoveryError } = await admin.auth.admin.generateLink({ type: 'recovery', email });
      if (recoveryError) throw new Error(`recovery: ${recoveryError.message}`);
      code = recovery.properties.email_otp;
    } else if (resetOwnLogin && email.endsWith(phoneLoginDomain)) {
      const { data: recovery, error: recoveryError } = await admin.auth.admin.generateLink({ type: 'recovery', email });
      if (recoveryError) throw new Error(`recovery: ${recoveryError.message}`);
      const { error } = await admin.auth.admin.updateUserById(recovery.user.id, {
        user_metadata: { ...recovery.user.user_metadata, needs_password: true },
      });
      if (error) throw new Error(`metadata: ${error.message}`);
      code = recovery.properties.email_otp;
    }
  }

  // A previous invite to a mistyped address is dropped, so its code can't be used later.
  const newUserId = invited?.user?.id;
  if (previous && previous.id !== newUserId && !previous.email_confirmed_at) {
    const { error } = await admin.auth.admin.deleteUser(previous.id);
    if (error) console.error('previous invite:', error.message);
  }

  // Only the owner gets here (check_teacher_invite), and the code is a one-time login for the teacher.
  return reply({ code });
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
