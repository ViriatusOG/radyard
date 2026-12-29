const { test, expect } = require('@playwright/test')
const { spawn } = require('node:child_process')
const { once } = require('node:events')
const { randomUUID } = require('node:crypto')
const { mkdtemp, rm } = require('node:fs/promises')
const { createServer } = require('node:http')
const { tmpdir } = require('node:os')
const path = require('node:path')

test('first run, model controls, navigation, restart and logout', async ({ page }) => {
  const binary = process.env.RADYARD_TEST_SERVER
  if (!binary || !path.isAbsolute(binary)) throw Error('Set RADYARD_TEST_SERVER to the absolute server binary path')
  const host = '127.0.0.1'
  const probe = createServer().listen(8080, host)
  await once(probe, 'listening')
  await new Promise(resolve => probe.close(resolve))

  const calls = []
  let state = 'unloaded'
  const chats = []
  const engine = createServer(async (req, res) => {
    if (req.url === '/v1/chat/completions') {
      let body = ''
      for await (const chunk of req) body += chunk
      chats.push({ body: JSON.parse(body), authorization: req.headers.authorization })
      res.writeHead(200, { 'Content-Type': 'application/json' })
      res.end(JSON.stringify({ choices: [{ message: { content: 'Hello <local> user' } }] }))
      return
    }
    if (req.method === 'POST') {
      calls.push(req.url)
      state = req.url.endsWith('/load?wait=0') ? 'loaded' : 'unloaded'
    }
    res.writeHead(200, { 'Content-Type': 'application/json' })
    res.end(JSON.stringify({ status: 'ok', models: [{ id: 'demo', state }], cards: [] }))
  }).listen(0, host)
  await once(engine, 'listening')
  const dir = await mkdtemp(path.join(tmpdir(), 'radyard-browser-'))
  let child
  async function start() {
    child = spawn(binary, [], {
      stdio: 'inherit',
      env: {
        PATH: process.env.PATH,
        LD_LIBRARY_PATH: process.env.LD_LIBRARY_PATH,
        RADYARD_DATA_DIR: dir,
        RADYARD_PREFLIGHT_BIN: process.env.RADYARD_TEST_PREFLIGHT || path.join(path.dirname(binary), 'preflight'),
        RADIANCE_URL: 'http://' + host + ':' + engine.address().port
      }
    })
    await once(child, 'spawn')
    await expect.poll(async () => {
      if (child.exitCode !== null) throw Error('Server exited during startup')
      return fetch('http://127.0.0.1:8080/health').then(r => r.ok, () => false)
    }).toBe(true)
  }
  async function stop() {
    if (child?.pid && child.exitCode === null && child.signalCode === null) {
      const exited = once(child, 'exit')
      child.kill()
      await exited
    }
  }
  const password = randomUUID()
  async function signIn(first) {
    await page.locator('[name=username]').fill('local-admin')
    await page.locator('[name=password]').fill(password)
    if (first) await page.locator('[name=password_confirm]').fill(password)
    await page.getByRole('button', { name: 'Continue' }).click()
    await expect(page.getByText('Signed in as', { exact: false })).toBeVisible()
  }
  try {
    await start()
    await page.goto('/')
    await expect(page).toHaveURL(/\/setup$/)
    await signIn(true)
    for (const [label, result] of [['Load model', 'Loaded'], ['Unload model', 'Unloaded']]) {
      await page.getByLabel('Radiance model ID').fill('demo')
      await page.getByRole('button', { name: label, exact: true }).click()
      await expect(page.getByRole('alert')).toContainText('demo · ' + result)
      await page.getByText('Return to overview').click()
    }
    expect(calls).toEqual(['/admin/models/demo/load?wait=0', '/admin/models/demo/unload'])
    await stop()
    await start()
    await page.goto('/')
    await expect(page).toHaveURL(/\/login$/)
    await signIn(false)
    await page.goto('/connect')
    await page.getByLabel('Application name').fill('browser')
    await page.getByLabel('Allowed models').fill('demo')
    await page.getByRole('button', { name: 'Create key' }).click()
    const key = await page.getByLabel('Your API key').inputValue()
    expect(key.length).toBeGreaterThan(32)
    async function chat(model) {
      await page.goto('/playground')
      await page.locator('[name=model]').fill(model)
      await page.getByLabel('Gateway API key').fill(key)
      await page.getByLabel('Prompt').fill('Hello')
      await page.getByRole('button', { name: 'Send through gateway' }).click()
    }
    await chat('other')
    await expect(page.getByRole('alert')).toContainText('Forbidden')
    await chat('demo')
    await expect(page.locator('pre')).toHaveText('Hello <local> user')
    await page.goto('/connect')
    await page.getByLabel('Key ID').fill('1')
    await page.getByRole('button', { name: 'Revoke key' }).click()
    await expect(page.getByRole('heading', { name: 'API key revoked' })).toBeVisible()
    await chat('demo')
    await expect(page.getByRole('alert')).toContainText('KeyRevoked')
    expect(chats).toEqual([{
      body: { model: 'demo', messages: [{ role: 'user', content: 'Hello' }], stream: false },
      authorization: undefined
    }])
    await page.setViewportSize({ width: 390, height: 844 })
    const nav = page.getByRole('navigation', { name: 'Primary navigation' })
    for (const href of await nav.locator('a').evaluateAll(links => links.map(link => link.pathname))) {
      const response = await page.goto(href)
      expect(response.status(), href).toBe(200)
      await expect(nav.locator('[aria-current=page]')).toHaveAttribute('href', href)
      expect(await page.evaluate(() => document.documentElement.scrollWidth), href).toBeLessThanOrEqual(390)
    }
    await nav.getByText('Models', { exact: true }).click()
    await page.getByLabel('Search Hugging Face').fill('demo')
    await page.getByRole('button', { name: 'Search', exact: true }).click()
    await expect(page.getByRole('heading', { name: 'Model search failed' })).toBeVisible()
    await expect(page.getByRole('alert')).toContainText('Unsupported')
    await page.getByRole('button', { name: 'Log out' }).click()
    await expect(page).toHaveURL(/\/login$/)
  } finally {
    await stop()
    engine.close()
    await rm(dir, { recursive: true, force: true })
  }
})
