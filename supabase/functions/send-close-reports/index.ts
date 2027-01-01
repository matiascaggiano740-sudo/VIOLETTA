import { createClient } from 'npm:@supabase/supabase-js@2'
Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') return new Response('Method not allowed', { status: 405 })
  const expected = Deno.env.get('CLOSE_REPORT_WORKER_TOKEN') || ''
  const supplied = (req.headers.get('Authorization') || '').replace(/^Bearer\s+/i, '')
  if (!expected || supplied !== expected) return new Response('Unauthorized', { status: 401 })
  const resendKey = Deno.env.get('RESEND_API_KEY') || '', from = Deno.env.get('CLOSE_REPORT_FROM') || ''
  if (!resendKey || !from) return Response.json({ error: 'Email sender not configured' }, { status: 503 })
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || ''
  const supabaseUrl = Deno.env.get('SUPABASE_URL') || ''
  if (!serviceKey || !supabaseUrl) return Response.json({ error: 'Worker database not configured' }, { status: 503 })
  const db = createClient(supabaseUrl, serviceKey)
  const { data: rows, error } = await db.rpc('claim_violetta_mail_outbox', { p_limit: 25 })
  if (error) return Response.json({ error: error.message }, { status: 500 })
  let sent = 0, failed = 0
  for (const row of rows || []) {
    try {
      const response = await fetch('https://api.resend.com/emails', { method: 'POST', headers: { Authorization: `Bearer ${resendKey}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ from, to: [row.recipient], subject: row.subject, text: row.body_text }) })
      if (!response.ok) throw new Error((await response.text()).slice(0, 400))
      const { error: updateError } = await db.from('merchant_mail_outbox').update({ status: 'sent', error_text: null, sent_at: new Date().toISOString() }).eq('id', row.id).eq('status', 'sending')
      if (updateError) throw updateError
      sent++
    } catch (e) {
      await db.from('merchant_mail_outbox').update({ status: 'failed', error_text: String(e).slice(0, 400), sent_at: null }).eq('id', row.id).eq('status', 'sending')
      failed++
    }
  }
  return Response.json({ claimed: (rows || []).length, sent, failed })
})
