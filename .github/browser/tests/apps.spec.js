const { test, expect } = require('@playwright/test')
const { spawn } = require('node:child_process')
const { once } = require('node:events')
const { randomUUID } = require('node:crypto')
const { mkdtemp, rm } = require('node:fs/promises')
const { createServer, request } = require('node:http')
const { tmpdir } = require('node:os')
const path = require('node:path')
const { watchConsole } = require('./support')

// An outside app talks to Radyard with a key and no browser session.
test('another app can list models, chat and stream with an API key', async ({ page }) => {
  page.setDefaultTimeout(5000)
  const binary = process.env.RADYARD_TEST_SERVER
  if (!binary || !path.isAbsolute(binary)) throw Error('Set RADYARD_TEST_SERVER to the absolute server binary path')
  const host = '127.0.0.1'
  const port = Number(process.env.RADYARD_PORT || 8080)
  const base = 'http://' + host + ':' + port
  const seen = []
  const streams = []
  const engine = createServer(async (req, res) => {
    const parts = []
    for await (const part of req) parts.push(part)
    const body = Buffer.concat(parts).toString()
    seen.push({ url: req.url, headers: req.headers, body })
    const reply = (status, value) => {
      res.writeHead(status, { 'Content-Type': 'application/json', 'Set-Cookie': 'engine=1', 'Access-Control-Allow-Origin': '*' })
      res.end(JSON.stringify(value))
    }
    if (!req.url.startsWith('/v1/')) {
      const model = id => ({ id, state: 'loaded', cards: [0], vram_bytes_per_card: 1, host_bytes: 0, host_pinned_bytes: 0, drive_bytes: 0 })
      return reply(200, { status: 'ok', uptime_s: 3, models: [model('demo'), model('private')], cards: [{ card: 0, name: 'Test GPU', vram_bytes: 17179869184, used_bytes: 0, busy: 0, temp_c: 30 }] })
    }
    const asked = JSON.parse(body)
    if (asked.fail) return reply(400, { error: { message: 'too long' } })
    if (!asked.stream) return reply(200, { usage: { total_tokens: 11 }, choices: [{ message: { content: 'Hi' } }] })
    res.writeHead(200, { 'Content-Type': 'text/event-stream' })
    res.write('data: {"n":1}\n\n')
    const stream = { res, closed: false }
    res.on('close', () => { stream.closed = true })
    streams.push(stream)
  }).listen(0, host)
  await once(engine, 'listening')
  const dir = await mkdtemp(path.join(tmpdir(), 'radyard-apps-'))
  const child = spawn(binary, [], {
    stdio: ['ignore', 'inherit', 'pipe'],
    env: {
      PATH: process.env.PATH, LD_LIBRARY_PATH: process.env.LD_LIBRARY_PATH, RADYARD_PORT: String(port), HF_HUB_OFFLINE: '1',
      RADYARD_GPU_PCI: '0000:01:00.0', RADYARD_DATA_DIR: dir,
      RADYARD_PREFLIGHT_BIN: process.env.RADYARD_TEST_PREFLIGHT || path.join(path.dirname(binary), 'preflight'),
      RADIANCE_URL: 'http://' + host + ':' + engine.address().port
    }
  })
  const setupCode = watchConsole(child)
  const chat = (key, body, signal, url = '/v1/chat/completions') => fetch(base + url, {
    method: 'POST', signal, redirect: 'manual',
    headers: { Authorization: 'Bearer ' + key, 'Content-Type': 'application/json' },
    body: typeof body === 'string' ? body : JSON.stringify(body)
  })
  try {
    await expect.poll(() => fetch(base + '/health').then(r => r.ok, () => false)).toBe(true)
    // Before setup there are no keys, and an app gets an answer it can read instead of a redirect.
    expect((await fetch(base + '/v1/models', { redirect: 'manual' })).status).toBe(401)
    await page.goto('/')
    const password = randomUUID()
    await page.getByLabel('Setup code').fill(setupCode())
    await page.locator('[name=username]').fill('local-admin')
    await page.locator('[name=password]').fill(password)
    await page.locator('[name=password_confirm]').fill(password)
    await page.getByRole('button', { name: 'Continue' }).click()
    await expect(page.locator('.account-menu summary')).toHaveText('local-admin')
    await page.goto('/connect')
    await page.getByLabel('Application name').fill('editor')
    await page.getByLabel('Allowed models').fill('demo')
    await page.getByRole('button', { name: 'Create key' }).click()
    const key = await page.getByLabel('Your API key').inputValue()
    await expect(page.getByLabel('Base URL')).toHaveValue(base + '/v1')

    const list = await fetch(base + '/v1/models', { headers: { Authorization: 'Bearer ' + key } })
    expect((await list.json()).data.map(model => model.id)).toEqual(['demo'])
    expect((await fetch(base + '/v1/models', { headers: { 'X-Api-Key': key } })).status).toBe(200)

    const body = { model: 'demo', messages: [{ role: 'system', content: 'Be brief' }, { role: 'user', content: 'Hello' }], temperature: 0.25 }
    const plain = await chat(key, body)
    expect(plain.status).toBe(200)
    expect((await plain.json()).choices[0].message.content).toBe('Hi')
    expect(plain.headers.get('set-cookie')).toBe(null)
    expect(plain.headers.get('access-control-allow-origin')).toBe(null)
    const sent = seen.findLast(item => item.url === '/v1/chat/completions')
    expect(sent.body).toBe(JSON.stringify(body))
    expect(JSON.stringify(sent.headers)).not.toContain(key)
    for (const url of ['/v1/completions', '/v1/messages', '/v1/embeddings', '/v1/rerank']) {
      expect((await chat(key, { model: 'demo' }, undefined, url)).status).toBe(200)
      expect(seen.at(-1).url).toBe(url)
    }

    // The first part arrives while the engine is still writing.
    const live = await chat(key, { ...body, stream: true })
    expect(live.headers.get('content-type')).toBe('text/event-stream')
    const reader = live.body.getReader()
    const text = async () => Buffer.from((await reader.read()).value || []).toString()
    expect(await text()).toBe('data: {"n":1}\n\n')
    expect(streams[0].closed).toBe(false)
    streams[0].res.end('data: [DONE]\n\n')
    expect(await text()).toBe('data: [DONE]\n\n')
    expect((await reader.read()).done).toBe(true)

    // Hanging up stops the engine once it writes its next words.
    const stop = new AbortController()
    const dropped = await chat(key, { ...body, stream: true }, stop.signal)
    await dropped.body.getReader().read()
    stop.abort()
    await expect.poll(() => {
      if (!streams[1].closed) streams[1].res.write('data: {"n":2}\n\n')
      return streams[1].closed
    }).toBe(true)

    // Open streams hold no worker, so pages and more requests still get through.
    const many = await Promise.all(Array.from({ length: 50 }, () => chat(key, { ...body, stream: true })))
    expect(many.every(item => item.status === 200)).toBe(true)
    expect((await page.goto('/')).status()).toBe(200)
    expect((await chat(key, body)).status).toBe(200)
    for (const stream of streams.slice(2)) stream.res.end()
    await Promise.all(many.map(item => item.text()))

    const before = seen.length
    const refused = async (response, status, code) => {
      expect(response.status).toBe(status)
      expect((await response.json()).error.code).toBe(code)
    }
    await refused(await chat('wrong', body), 401, 'invalid_api_key')
    await refused(await chat(key, { ...body, model: 'private' }), 403, 'model_not_allowed')
    await refused(await chat(key, '{"model":"demo","model":"private"}'), 400, 'invalid_model')
    await refused(await chat(key, 'not json'), 400, 'invalid_model')
    expect((await fetch(base + '/v1/files', { headers: { Authorization: 'Bearer ' + key } })).status).toBe(404)
    // A stranger is refused before sending a large body.
    const early = request(base + '/v1/chat/completions', { method: 'POST', headers: { 'Content-Length': 30000000 } })
    early.on('error', () => {})
    early.write('{')
    const [answer] = await once(early, 'response')
    expect(answer.statusCode).toBe(401)
    early.destroy()
    expect(seen.length).toBe(before)

    const large = await chat(key, { ...body, image: 'x'.repeat(20000000) })
    expect(large.status).toBe(200)
    await large.text()
    expect((await chat(key, { ...body, image: 'x'.repeat(34000000) }).catch(() => ({ status: 413 }))).status).toBe(413)
    // The engine's own error reaches the app.
    const failed = await chat(key, { ...body, fail: true })
    expect(failed.status).toBe(400)
    expect((await failed.json()).error.message).toBe('too long')

    await page.goto('/connect')
    await page.locator('.key-row').filter({ hasText: 'editor' }).getByRole('button', { name: 'Revoke key' }).click()
    await refused(await chat(key, body), 401, 'revoked_api_key')

    await page.goto('/connect')
    await page.getByLabel('Application name').fill('offline')
    await page.getByRole('button', { name: 'Create key' }).click()
    const second = await page.getByLabel('Your API key').inputValue()
    engine.closeAllConnections()
    engine.close()
    expect((await chat(second, body)).status).toBe(502)
    await refused(await fetch(base + '/v1/models', { headers: { Authorization: 'Bearer ' + second } }), 503, 'unavailable')
  } finally {
    child.kill()
    engine.closeAllConnections()
    engine.close()
    await rm(dir, { recursive: true, force: true })
  }
})
