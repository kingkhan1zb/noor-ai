// Noor AI - delete the calling user's account and everything stored for it.
//
// The caller is identified from the JWT Supabase passes in the Authorization
// header; only that user can ever be deleted. Storage objects under
// `<uid>/` in the avatars and recitations buckets are removed first, then the
// auth user itself (study_documents rows cascade from auth.users).
//
// Deploy (from the repository root, with the Supabase CLI logged in):
//   supabase functions deploy delete-account --project-ref nyegigveknyaromxhzgq
//
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are injected automatically by the
// Edge Functions runtime; no secrets need to be set. The service key is never
// logged or returned.

import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const buckets = ['avatars', 'recitations'] as const;

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

/** Recursively deletes every object stored under `prefix`. */
async function deleteFolder(
  admin: SupabaseClient,
  bucket: string,
  prefix: string,
): Promise<void> {
  const { data: entries, error } = await admin.storage
    .from(bucket)
    .list(prefix, { limit: 1000 });
  if (error) throw error;
  if (!entries?.length) return;

  const files: string[] = [];
  for (const entry of entries) {
    const path = `${prefix}/${entry.name}`;
    // Folders are returned with a null id and no metadata.
    if (entry.id === null) {
      await deleteFolder(admin, bucket, path);
    } else {
      files.push(path);
    }
  }
  if (files.length) {
    const { error: removeError } = await admin.storage.from(bucket).remove(files);
    if (removeError) throw removeError;
  }
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return json({ error: 'Method not allowed' }, 405);
  }

  const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '').trim();
  if (!token) return json({ error: 'Missing authorization token' }, 401);

  const url = Deno.env.get('SUPABASE_URL');
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !serviceKey) return json({ error: 'Server is not configured' }, 500);

  const admin = createClient(url, serviceKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  // Validates the JWT against the auth server; never trust an unverified uid.
  const { data: userData, error: userError } = await admin.auth.getUser(token);
  if (userError || !userData.user) {
    return json({ error: 'Invalid or expired session' }, 401);
  }
  const uid = userData.user.id;

  for (const bucket of buckets) {
    try {
      await deleteFolder(admin, bucket, uid);
    } catch (error) {
      // Storage cleanup is best-effort: the account deletion below is the
      // user's actual intent, so a storage hiccup must not block it.
      console.error(
        `delete-account: storage cleanup failed in ${bucket}`,
        error instanceof Error ? error.message : String(error),
      );
    }
  }

  const { error: deleteError } = await admin.auth.admin.deleteUser(uid);
  if (deleteError) {
    console.error('delete-account: auth user deletion failed', deleteError.message);
    return json({ error: 'Account could not be deleted' }, 500);
  }

  return json({ deleted: true });
});
