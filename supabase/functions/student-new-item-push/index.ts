// Sends a "new item" notification to every student phone that allowed notifications
// (Android and iPhone through Firebase) and to students' browsers (web push).
// Called only by the database, with the internal secret header.
import { createClient } from 'npm:@supabase/supabase-js@2.110.7';
import { importPKCS8, SignJWT } from 'npm:jose@6.1.0';
import webpush from 'npm:web-push@3.6.7';

function response(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' },
  });
}

function clean(value: unknown, max = 700) {
  return String(value ?? '').trim().slice(0, max);
}

async function googleAccessToken(service: any) {
  const now = Math.floor(Date.now() / 1000);
  const key = await importPKCS8(String(service.private_key || ''), 'RS256');
  const assertion = await new SignJWT({ scope: 'https://www.googleapis.com/auth/firebase.messaging' })
    .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
    .setIssuer(String(service.client_email || ''))
    .setSubject(String(service.client_email || ''))
    .setAudience('https://oauth2.googleapis.com/token')
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(key);
  const r = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
  });
  if (!r.ok) throw new Error('firebase_auth_failed');
  const body = await r.json();
  if (!body?.access_token) throw new Error('firebase_token_missing');
  return String(body.access_token);
}

// Runs [work] over [items] with at most [limit] at the same time.
async function eachLimited<T>(items: T[], limit: number, work: (item: T) => Promise<void>) {
  let next = 0;
  const runners = Array.from({ length: Math.min(limit, items.length) }, async () => {
    while (next < items.length) {
      const item = items[next++];
      try { await work(item); } catch (_) { /* counted inside work */ }
    }
  });
  await Promise.all(runners);
}

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') return response({ ok: false, error: 'method_not_allowed' }, 405);
  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    if (!supabaseUrl || !serviceKey) throw new Error('server_settings_missing');
    const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

    const suppliedSecret = clean(req.headers.get('x-alin-internal'), 300);
    const { data: expectedSecret, error: secretError } = await admin.rpc('alin_internal_order_push_secret');
    if (secretError || !expectedSecret || suppliedSecret !== String(expectedSecret)) {
      return response({ ok: false, error: 'unauthorized' }, 401);
    }

    const raw = await req.json();
    const body = raw?.record && typeof raw.record === 'object' ? raw.record : raw;
    const notificationId = clean(body.notification_id ?? body.id, 140);
    const title = clean(body.title, 160) || 'تم إضافة منتج';
    const message = clean(body.message, 700);
    const link = clean(body.link ?? body.url, 500);
    const type = clean(body.type, 60) || 'new_item';
    if (!notificationId || !message) return response({ ok: false, error: 'invalid_payload' }, 400);

    // ---- phones (Firebase) ----
    let sent = 0, failed = 0, stale = 0, devices = 0;
    const { data: serviceRaw, error: serviceError } = await admin.rpc('alin_firebase_service_account_json');
    if (serviceError) throw serviceError;
    const service = JSON.parse(typeof serviceRaw === 'string' ? serviceRaw : '{}');
    if (service?.private_key && service?.client_email && service?.project_id) {
      const access = await googleAccessToken(service);
      const { data: targets, error: targetError } = await admin.rpc('alin_fcm_push_targets', { p_student_id: null });
      if (targetError) throw targetError;
      const tokens = [...new Set((targets || []).map((t: any) => String(t.token || '')).filter(Boolean))];
      devices = tokens.length;
      const endpoint = `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(String(service.project_id))}/messages:send`;
      await eachLimited(tokens, 20, async (token) => {
        const r = await fetch(endpoint, {
          method: 'POST',
          headers: { Authorization: `Bearer ${access}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({
            message: {
              token,
              notification: { title, body: message },
              data: { notification_id: notificationId, type, title, message, link, url: link },
              android: { priority: 'high', notification: { channel_id: 'alin_general', default_sound: true } },
              apns: { headers: { 'apns-priority': '10' }, payload: { aps: { sound: 'default' } } },
            },
          }),
        });
        if (r.ok) { sent++; return; }
        failed++;
        const text = await r.text();
        if (r.status === 404 || /UNREGISTERED|registration-token-not-registered/i.test(text)) {
          await admin.rpc('alin_disable_fcm_token', { p_token: token });
          stale++;
        }
      });
    }

    // ---- browsers (web push) ----
    let webSent = 0, webFailed = 0;
    const { data: subs } = await admin.from('push_subscriptions')
      .select('id,endpoint,p256dh,auth').eq('status', 'active');
    if ((subs || []).length) {
      const { data: cfg } = await admin.from('push_config')
        .select('vapid_public_key,vapid_private_key,subject').eq('id', 'main').maybeSingle();
      const vapidPublic = Deno.env.get('VAPID_PUBLIC_KEY') || String(cfg?.vapid_public_key || '');
      const vapidPrivate = Deno.env.get('VAPID_PRIVATE_KEY') || String(cfg?.vapid_private_key || '');
      const subject = Deno.env.get('VAPID_SUBJECT') || String(cfg?.subject || 'mailto:admin@alinplatform.com');
      if (vapidPublic && vapidPrivate) {
        webpush.setVapidDetails(subject, vapidPublic, vapidPrivate);
        const itemId = (() => { try { return new URL(link).searchParams.get('item') || ''; } catch (_) { return ''; } })();
        const payload = JSON.stringify({
          title, body: message, tag: notificationId, notification_id: notificationId,
          icon: './assets/icons/alin-icon-192-v2.png', badge: './assets/icons/alin-icon-192-v2.png',
          url: itemId ? `./index.html?item=${encodeURIComponent(itemId)}` : './index.html',
        });
        const staleWeb: string[] = [];
        await eachLimited(subs || [], 20, async (s: any) => {
          try {
            await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, payload, { TTL: 86400 });
            webSent++;
          } catch (e: any) {
            webFailed++;
            if ([404, 410].includes(Number(e?.statusCode || 0))) staleWeb.push(s.id);
          }
        });
        if (staleWeb.length) {
          await admin.from('push_subscriptions').update({ status: 'inactive', updated_at: new Date().toISOString() }).in('id', staleWeb);
        }
      }
    }

    return response({ ok: true, notification_id: notificationId, devices, sent, failed, stale_disabled: stale, web_sent: webSent, web_failed: webFailed });
  } catch (error: any) {
    return response({ ok: false, error: clean(error?.message || 'student_push_failed', 220) }, 400);
  }
});
