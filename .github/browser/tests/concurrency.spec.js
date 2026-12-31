const { test, expect } = require('@playwright/test')
const { spawn } = require('node:child_process')
const { once } = require('node:events')
const { randomUUID } = require('node:crypto')
const { mkdtemp, rm, writeFile } = require('node:fs/promises')
const { createServer } = require('node:http')
const { tmpdir } = require('node:os')
const path = require('node:path')
const { watchConsole } = require('./support')

// The engine here never answers until the test says so. Before requests ran at the same
// time, every other page waited for it.
test('pages keep loading during chat, benchmarks and activation', async ({ page, context }) => {
  page.setDefaultTimeout(5000)
  const binary = process.env.RADYARD_TEST_SERVER
  if (!binary || !path.isAbsolute(binary)) throw Error('Set RADYARD_TEST_SERVER to the absolute server binary path')
  const host = '127.0.0.1'
  const port = Number(process.env.RADYARD_PORT || 8080)
  let held = []
  const release = () => { for (const answer of held) answer(); held = [] }
  const engine = createServer(async (req, res) => {
    let body = ''
    for await (const part of req) body += part
    const reply = value => {
      res.writeHead(200, { 'Content-Type': 'application/json' })
      res.end(JSON.stringify(value))
    }
    if (req.url === '/v1/chat/completions') {
      held.push(() => reply({ usage: { completion_tokens: 5 }, choices: [{ message: { content: 'Late reply' } }] }))
    } else if (req.url === '/admin/models/demo/load?wait=1') held.push(() => reply({}))
    else if (req.url === '/admin/reload/check') reply({ models: ['demo'], virtual: [] })
    else {
      reply({ status: 'ok', uptime_s: 3, models: [{ id: 'demo', state: 'unloaded', cards: [0], vram_bytes_per_card: 1, host_bytes: 0, host_pinned_bytes: 0, drive_bytes: 0 }],
        cards: [{ card: 0, name: 'Test GPU', vram_bytes: 17179869184, used_bytes: 0, busy: 0, temp_c: 30 }] })
    }
  }).listen(0, host)
  await once(engine, 'listening')
  const dir = await mkdtemp(path.join(tmpdir(), 'radyard-concurrency-'))
  const config = path.join(dir, 'radiance.yaml')
  const validator = path.join(dir, 'radiance')
  await writeFile(config, '# radyard-managed-fleet\nmemory:\n  gpu-headroom-mib: 256\nmodels: {}\n')
  await writeFile(validator, '#!/bin/sh\nexit 0\n', { mode: 0o700 })
  const child = spawn(binary, [], {
    stdio: ['ignore', 'inherit', 'pipe'],
    env: {
      PATH: process.env.PATH,
      LD_LIBRARY_PATH: process.env.LD_LIBRARY_PATH,
      RADYARD_HOST_BIN: path.resolve(__dirname, '../../../tools/radyard-host'),
      RADYARD_MANAGED_CONFIG: config,
      RADYARD_RADIANCE_BIN: validator,
      RADYARD_PORT: String(port),
      HF_HUB_OFFLINE: '1',
      RADYARD_GPU_PCI: '0000:01:00.0',
      RADYARD_DATA_DIR: dir,
      RADYARD_PREFLIGHT_BIN: process.env.RADYARD_TEST_PREFLIGHT || path.join(path.dirname(binary), 'preflight'),
      RADIANCE_URL: 'http://' + host + ':' + engine.address().port
    }
  })
  const setupCode = watchConsole(child)
  try {
    await expect.poll(() => fetch('http://' + host + ':' + port + '/health').then(r => r.ok, () => false)).toBe(true)
    await page.goto('/')
    const password = randomUUID()
    await page.getByLabel('Setup code').fill(setupCode())
    await page.locator('[name=username]').fill('local-admin')
    await page.locator('[name=password]').fill(password)
    await page.locator('[name=password_confirm]').fill(password)
    await page.getByRole('button', { name: 'Continue' }).click()
    await expect(page.locator('.account-menu summary')).toHaveText('local-admin')
    const csrf = await page.locator('[name=csrf_token]').first().inputValue()
    const post = (url, form) => context.request.post(url, { form: { csrf_token: csrf, ...form } })
    const other = await context.newPage()
    other.setDefaultTimeout(5000)
    async function othersLoad() {
      for (const url of ['/', '/models?tab=library', '/presets', '/settings']) {
        const response = await other.goto(url, { timeout: 5000 })
        expect(response.status()).toBe(200)
      }
    }

    await page.goto('/playground')
    await page.locator('[name=model]').fill('demo')
    await page.getByLabel('Prompt').fill('Take your time')
    await page.getByRole('button', { name: 'Send through gateway' }).click()
    await expect.poll(() => held.length).toBe(1)
    await othersLoad()
    release()
    await expect(page.getByText('Late reply')).toBeVisible()

    await page.goto('/connect')
    await page.getByLabel('Application name').fill('benchmarks')
    await page.getByRole('button', { name: 'Create key' }).click()
    const key = await page.getByLabel('Your API key').inputValue()
    // More than the six connections a browser opens to one server.
    await page.goto('/benchmarks')
    await page.getByLabel('Served model ID').fill('demo')
    await page.getByLabel('Configuration label').fill('eight')
    await page.getByLabel('Gateway API key').fill(key)
    await page.getByLabel('Measured batches').fill('1')
    await page.getByLabel('Parallel requests', { exact: true }).fill('8')
    await page.locator('[name=warm]').uncheck()
    await page.getByLabel('I understand').check()
    await page.getByText('Run test', { exact: true }).click()
    await expect.poll(() => held.length).toBe(8)
    await othersLoad()
    release()
    await expect(page.locator('#sample-status')).toContainText('Completed 8 measured requests')
    await expect(page.locator('#runs article')).toContainText('8 requests')

    await post('/presets/create', { model: 'demo', name: 'slow', cards: '0000:01:00.0', tensor_parallel_width: '1', slots: '1' })
    const preset = { model: 'demo', name: 'slow', version: '1' }
    const review = await post('/presets/managed', preset)
    expect(review.status()).toBe(200)
    const expected = (await review.text()).split('\n')[0]
    const activation = post('/presets/managed', { ...preset, expected, load: 'true' })
    await expect.poll(() => held.length).toBe(1)
    await othersLoad()
    // A second engine change must be refused, not run alongside the first.
    expect((await post('/presets/managed', { ...preset, expected, load: 'true' })).status()).toBe(423)
    expect((await post('/models/unload', { model: 'demo' })).status()).toBe(409)
    await other.goto('/')
    await other.locator('#overview-preset').selectOption('slow')
    await other.locator('#deploy').click()
    await expect(other.locator('#deploy-status')).toContainText('Another preset is being activated')
    release()
    expect((await activation).status()).toBe(200)
    expect((await post('/presets/managed', preset)).status()).toBe(200)
  } finally {
    release()
    child.kill()
    engine.closeAllConnections()
    engine.close()
    await rm(dir, { recursive: true, force: true })
  }
})
