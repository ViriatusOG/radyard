const { test, expect } = require('@playwright/test')
const { spawn, spawnSync } = require('node:child_process')
const { once } = require('node:events')
const { randomUUID, createHash } = require('node:crypto')
const { existsSync } = require('node:fs')
const { mkdtemp, mkdir, readFile, rm, stat, writeFile } = require('node:fs/promises')
const { createServer } = require('node:http')
const { tmpdir } = require('node:os')
const path = require('node:path')
const { watchConsole } = require('./support')

test('accounts, presets, model files, key limits and backups are managed safely', async ({ page, browser }) => {
  page.setDefaultTimeout(5000)
  const binary = process.env.RADYARD_TEST_SERVER
  if (!binary || !path.isAbsolute(binary)) throw Error('Set RADYARD_TEST_SERVER to the absolute server binary path')
  const host = '127.0.0.1'
  const port = Number(process.env.RADYARD_PORT || 8080)
  const base = 'http://' + host + ':' + port
  const engine = createServer(async (req, res) => {
    for await (const part of req) void part
    const model = id => ({ id, state: 'loaded', cards: [0], vram_bytes_per_card: 1, host_bytes: 0, host_pinned_bytes: 0, drive_bytes: 0 })
    res.setHeader('Content-Type', 'application/json')
    res.end(JSON.stringify(req.url.startsWith('/v1/')
      ? { usage: { total_tokens: 11 }, choices: [{ message: { content: 'Hi' } }] }
      : { status: 'ok', uptime_s: 3, models: [model('demo'), model('private')], cards: [{ card: 0, name: 'Test GPU', vram_bytes: 17179869184, used_bytes: 0, busy: 0, temp_c: 30 }] }))
  }).listen(0, host)
  await once(engine, 'listening')
  const dir = await mkdtemp(path.join(tmpdir(), 'radyard-controls-'))
  const files = path.join(dir, 'host/models')
  const jobs = path.join(dir, 'host/jobs')
  await mkdir(files, { recursive: true })
  await mkdir(jobs, { recursive: true })
  // Two finished downloads and one that waits.
  const keys = {}
  for (const name of ['used', 'spare', 'waiting']) {
    const text = 'weights of ' + name
    const sha256 = createHash('sha256').update(text).digest('hex')
    const key = keys[name] = sha256 + '.gguf'
    await writeFile(path.join(jobs, key + '.json'), JSON.stringify({ repo: 'team/' + name, commit: 'a'.repeat(40), file: name + '.gguf', sha256, size: text.length, mode: 'public' }))
    await writeFile(path.join(jobs, key + '.status'), name === 'waiting' ? 'Queued\n' : 'Verified\n')
    if (name !== 'waiting') await writeFile(path.join(files, key), text)
  }
  const env = {
    PATH: process.env.PATH, LD_LIBRARY_PATH: process.env.LD_LIBRARY_PATH, RADYARD_PORT: String(port), HF_HUB_OFFLINE: '1',
    RADYARD_GPU_PCI: '0000:01:00.0', RADYARD_DATA_DIR: dir,
    RADYARD_HOST_BIN: path.resolve(__dirname, '../../../tools/radyard-host'),
    RADYARD_PREFLIGHT_BIN: process.env.RADYARD_TEST_PREFLIGHT || path.join(path.dirname(binary), 'preflight'),
    RADIANCE_URL: 'http://' + host + ':' + engine.address().port
  }
  let child
  let setupCode
  const start = async () => {
    child = spawn(binary, [], { stdio: ['ignore', 'inherit', 'pipe'], env })
    setupCode = watchConsole(child)
    await expect.poll(() => fetch(base + '/health').then(r => r.ok, () => false)).toBe(true)
  }
  const stop = async () => {
    if (child.exitCode !== null) return
    const ended = once(child, 'exit')
    child.kill()
    await ended
  }
  const command = (...args) => spawnSync(binary, args, { env, encoding: 'utf8' })
  const signIn = async (target, name, password) => {
    await target.goto('/login')
    await target.locator('[name=username]').fill(name)
    await target.locator('[name=password]').fill(password)
    await target.getByRole('button', { name: 'Continue' }).click()
  }
  const chat = key => fetch(base + '/v1/chat/completions', {
    method: 'POST', headers: { Authorization: 'Bearer ' + key, 'Content-Type': 'application/json' },
    body: JSON.stringify({ model: 'demo', messages: [{ role: 'user', content: 'Hello' }] })
  })
  const other = await browser.newContext({ baseURL: base })
  const guest = await other.newPage()
  guest.setDefaultTimeout(5000)
  page.on('dialog', dialog => dialog.accept())
  guest.on('dialog', dialog => dialog.accept())
  const password = randomUUID()
  try {
    // The page never shows the setup code, and a wrong one creates nobody.
    await start()
    await page.goto('/')
    expect(await page.content()).not.toContain(setupCode())
    const setup = async code => {
      await page.getByLabel('Setup code').fill(code)
      await page.locator('[name=username]').fill('local-admin')
      await page.locator('[name=password]').fill(password)
      await page.locator('[name=password_confirm]').fill(password)
      await page.getByRole('button', { name: 'Continue' }).click()
    }
    await setup('guess')
    await expect(page.getByRole('alert')).toContainText('setup code')
    await setup(setupCode())
    await expect(page.locator('.account-menu summary')).toHaveText('local-admin')

    // Presets: create two, copy one, delete the copy.
    const create = async (name, file) => {
      await page.goto('/presets')
      await page.locator('#studio [name=model]').selectOption(path.join(files, keys[file]))
      await page.locator('#studio [name=name]').fill(name)
      await page.locator('[data-device]').first().check()
      await page.locator('#preset-create').click()
      await expect(page.locator('main')).toContainText(name)
    }
    await create('demo', 'used')
    await create('private', 'used')
    await page.goto('/presets')
    await expect(page.locator('#preset-actions')).toBeHidden()
    const names = target => target.locator('#preset-picker option').evaluateAll(all => all.map(item => item.value).filter(Boolean).sort())
    const pick = async (target, name) => target.locator('#preset-picker').selectOption(name)
    await pick(page, 'demo')
    await page.getByRole('button', { name: 'Duplicate' }).click()
    await expect(page.locator('#preset-picker')).toHaveValue('demo-copy')
    expect(await names(page)).toEqual(['demo', 'demo-copy', 'private'])
    await page.locator('#preset-actions').getByRole('button', { name: 'Delete' }).click()
    await expect(page.locator('#preset-picker option[value=demo-copy]')).toHaveCount(0)
    expect(await names(page)).toEqual(['demo', 'private'])

    // Model files: one a preset uses stays, a spare one goes, and a waiting download is cancelled.
    await page.goto('/models?tab=library')
    await page.getByRole('button', { name: 'Delete used.gguf' }).click()
    await expect(page.locator('main')).toContainText('uses this file')
    expect(existsSync(path.join(files, keys.used))).toBe(true)
    await page.goto('/models?tab=library')
    await page.getByRole('button', { name: 'Delete spare.gguf' }).click()
    await expect(page.getByRole('button', { name: 'Delete spare.gguf' })).toHaveCount(0)
    expect(existsSync(path.join(files, keys.spare))).toBe(false)
    await page.getByRole('button', { name: 'Cancel waiting.gguf' }).click()
    await expect(page.getByRole('button', { name: 'Cancel waiting.gguf' })).toHaveCount(0)
    expect(existsSync(path.join(jobs, keys.waiting + '.json'))).toBe(false)

    // A viewer gets one preset, and nothing else opens with it.
    const first = randomUUID()
    await page.goto('/settings/users')
    await page.getByText('Add user').click()
    await page.getByLabel('Username').fill('reviewer')
    await page.locator('details[open] [name=password]').first().fill(first)
    await page.getByRole('button', { name: 'Create account' }).click()
    await signIn(guest, 'reviewer', first)
    await expect(guest.locator('.account-menu summary')).toHaveText('reviewer')
    await guest.goto('/presets')
    await expect(guest.locator('#preset-picker')).toHaveCount(0)
    await page.getByText('reviewer · Viewer').click()
    await page.getByLabel('For models').selectOption('ManagePresets')
    await page.locator('details[open] select[name=model]').selectOption('demo')
    await page.getByRole('button', { name: 'Allow' }).first().click()
    await guest.goto('/presets')
    expect(await names(guest)).toEqual(['demo'])
    await expect(guest.locator('#preset-create')).toBeHidden()
    await expect(guest.getByRole('button', { name: 'Duplicate' })).toHaveCount(0)
    await pick(guest, 'demo')
    await guest.locator('#studio [name=context_length]').fill('8192')
    await guest.getByRole('button', { name: 'Save changes' }).click()
    await expect(guest.locator('main')).toContainText('Preset updated')
    const post = (url, values) => guest.evaluate(async ([url, values]) => {
      const token = document.querySelector('[name=csrf_token]').value
      return (await fetch(url, { method: 'POST', body: new URLSearchParams({ csrf_token: token, ...values }) })).status
    }, [url, values])
    const model = path.join(files, keys.used)
    expect(await post('/presets/delete', { model, name: 'private', expected_version: '1' })).toBe(403)
    expect(await post('/presets/clone', { model, name: 'demo' })).toBe(403)
    expect(await post('/presets/create', { model, name: 'extra' })).toBe(403)
    expect(await post('/models/files', { id: keys.used, op: 'delete' })).toBe(403)
    expect((await guest.goto('/settings/backup')).status()).toBe(403)

    // Keys: limits are shown, enforced and never dropped quietly.
    const makeKey = async (name, limits) => {
      await page.goto('/connect')
      await page.getByLabel('Application name').fill(name)
      await page.getByText('Usage limits').click()
      for (const [label, value] of Object.entries(limits)) await page.getByLabel(label).fill(value)
      await page.getByRole('button', { name: 'Create key' }).click()
    }
    await makeKey('late', { 'Last day it works (optional)': '2020-01-01' })
    await expect(page.locator('main')).toContainText('today or a later day')
    await makeKey('limited', { 'Last day it works (optional)': '2099-12-31', 'Requests per day': '2' })
    const key = await page.getByLabel('Your API key').inputValue()
    expect([(await chat(key)).status, (await chat(key)).status, (await chat(key)).status]).toEqual([200, 200, 429])
    await page.goto('/connect')
    await expect(page.locator('.key-row').filter({ hasText: 'limited' })).toContainText('Works until the end of 31 Dec 2099 (UTC) · 2 requests a day')
    await expect(page.locator('main')).not.toContainText('late')

    // Backup: it needs the password, and holds the accounts, presets and keys.
    await page.goto('/settings')
    await page.getByRole('link', { name: /^Backup/ }).click()
    await page.getByLabel('Your password').fill('wrong')
    await page.getByRole('button', { name: 'Download backup' }).click()
    await expect(page.getByRole('alert')).toContainText('isn’t your password')
    await page.getByLabel('Your password').fill(password)
    const [download] = await Promise.all([page.waitForEvent('download'), page.getByRole('button', { name: 'Download backup' }).click()])
    const backup = path.join(dir, 'copy.json')
    await download.saveAs(backup)
    const saved = JSON.parse(await readFile(backup, 'utf8'))
    expect([saved.accounts.includes('reviewer'), saved.presets.includes('demo'), saved.keys.includes('limited')]).toEqual([true, true, true])
    expect(JSON.stringify(saved)).not.toContain(key)

    // An administrator sets a new password, which signs the person out, then deletes the account.
    const second = randomUUID()
    const member = async () => {
      await page.goto('/settings/users')
      await page.getByText('reviewer · Viewer').click()
      return page.locator('details.panel[open]')
    }
    await (await member()).locator('[name=password]').fill(second)
    await page.getByRole('button', { name: 'Set password' }).click()
    await expect(page.locator('main')).toContainText('signed out everywhere')
    await guest.goto('/')
    await expect(guest).toHaveURL(/login/)
    await signIn(guest, 'reviewer', second)
    await expect(guest.locator('.account-menu summary')).toHaveText('reviewer')
    await (await member()).getByRole('button', { name: 'Delete account' }).click()
    await expect(page.getByText('reviewer · Viewer')).toHaveCount(0)
    await guest.goto('/')
    await expect(guest).toHaveURL(/login/)
    await page.getByText('local-admin · Admin').click()
    await expect(page.getByRole('button', { name: 'Delete account' })).toHaveCount(0)

    // The backup goes back at the next start. The running server is not touched.
    expect(command('restore-backup', path.join(dir, 'missing.json')).status).toBe(1)
    expect(command('restore-backup', backup).status).toBe(0)
    await page.goto('/settings/users')
    await expect(page.getByText('reviewer · Viewer')).toHaveCount(0)
    await stop()
    await start()
    await signIn(guest, 'reviewer', first)
    await expect(guest.locator('.account-menu summary')).toHaveText('reviewer')
    expect((await chat(key)).status).toBe(200)
    expect((await stat(path.join(dir, 'accounts.json'))).mode & 0o777).toBe(0o600)

    // Locked out: the server's own command sets a new password while Radyard runs.
    expect(command('reset-password', 'nobody').status).toBe(1)
    const reset = command('reset-password', 'local-admin')
    const fresh = reset.stderr.match(/^New password for local-admin: (\S+)$/m)[1]
    await signIn(page, 'local-admin', password)
    await expect(page.getByRole('alert')).toContainText('Invalid username or password')
    await signIn(page, 'local-admin', fresh)
    await expect(page.locator('.account-menu summary')).toHaveText('local-admin')
  } finally {
    await stop()
    await other.close()
    engine.closeAllConnections()
    engine.close()
    await rm(dir, { recursive: true, force: true })
  }
})
