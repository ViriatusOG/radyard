const { test, expect } = require('@playwright/test')
const { spawn } = require('node:child_process')
const { once } = require('node:events')
const { randomUUID } = require('node:crypto')
const { mkdtemp, rm, readFile, writeFile } = require('node:fs/promises')
const { createServer } = require('node:http')
const { tmpdir } = require('node:os')
const path = require('node:path')
const { watchConsole } = require('./support')

test('first run, model controls, navigation, restart and logout', async ({ page }) => {
  page.setDefaultTimeout(5000)
  const binary = process.env.RADYARD_TEST_SERVER
  if (!binary || !path.isAbsolute(binary)) throw Error('Set RADYARD_TEST_SERVER to the absolute server binary path')
  const host = '127.0.0.1'
  const port = Number(process.env.RADYARD_PORT || 8080)
  const probe = createServer().listen(port, host)
  await once(probe, 'listening')
  await new Promise(resolve => probe.close(resolve))

  const calls = []
  let state = 'unloaded'
  let kvSample = 4096
  const chats = []
  let candidate = ""
  const engine = createServer(async (req, res) => {
    if (req.url === '/admin/reload/check' && req.method === 'POST') {
      for await (const part of req) candidate += part
      res.writeHead(200, { 'Content-Type': 'application/json' })
      return res.end(JSON.stringify({models:['team-coding'],virtual:[]}))
    }
    if (req.url.startsWith('/stats?')) {
      res.writeHead(200, { 'Content-Type': 'application/json' })
      res.end(JSON.stringify({
        model: 'demo', max_num_seqs: 8, kv_bytes_used: ++kvSample * 1048576, kv_bytes_total: 8388608000,
        waiting: 1, kv_tokens_used: 103, kv_tokens_total: 4096,
        requests: [{slot: 0, state: 'decode', ctx: 103, output: 3, kv_tokens: 103, tps: 20.2, session_id: 'private-test-session'}, {slot: 2, state: 'done', tps: 18.57}],
        experts: {n_units: 20, tiers: [{name: 'VRAM', units: 10, bytes: 10485760}], layer_units: [20], layer_resident: [10]}
      }))
      return
    }
    if (req.url === '/v1/chat/completions') {
      let body = ''
      for await (const chunk of req) body += chunk
      chats.push({ body: JSON.parse(body), authorization: req.headers.authorization })
      res.writeHead(200, { 'Content-Type': 'application/json' })
      res.end(JSON.stringify({ usage: { completion_tokens: 5 }, choices: [{ message: { content: 'Hello <local> user' } }] }))
      return
    }
    if (req.method === 'POST') {
      calls.push(req.url)
      state = req.url.endsWith('/load?wait=0') ? 'loaded' : 'unloaded'
    }
    res.writeHead(200, { 'Content-Type': 'application/json' })
    res.end(JSON.stringify({ status: 'ok', uptime_s: 38.457514189, models: [{ id: 'demo', state, cards:[0,2], vram_bytes_per_card: 536870912, host_bytes: 10485760, host_pinned_bytes: 2097152, drive_bytes: 0 }],
      cards: [0,1,2].map(card=>({card,name:'Test GPU',vram_bytes:17179869184,used_bytes:1073741824,busy:card === 0 ? 0 : 42,temp_c:card === 2 ? undefined : 31.5})) }))
  }).listen(0, host)
  await once(engine, 'listening')
  const dir = await mkdtemp(path.join(tmpdir(), 'radyard-browser-'))
  const config = path.join(dir,'radiance.yaml')
  const validator = path.join(dir,'radiance')
  await writeFile(config, '# radyard-managed-fleet\nmemory:\n  gpu-headroom-mib: 256\nmodels: {}\n')
  await writeFile(validator, '#!/bin/sh\ntest "$1" = --config && test -f "$2" && test "$3" = --check\n',{mode:0o700})
  const hostHelper = path.join(dir, 'host-helper')
  const inventory = JSON.stringify({
    hardware: [{name: 'CPU', value: 'Test processor'}],
    software: [{name: 'Radiance (stable)', installed: 'v2.14.0', latest: 'v2.14.0', status: 'Current'}],
    checked: '2026-12-30 12:00:00 UTC'
  })
  await writeFile(hostHelper, `#!/bin/sh
case "$1" in
  inventory) printf '%s\n' '${inventory}' ;;
  dsh-version) printf '%s\n' dsh-v0.4.1-alpha.1 ;;
  *) exec "$RADYARD_TEST_REAL_HOST" "$@" ;;
esac
`, {mode: 0o700})
  let child
  let setupCode
  async function start() {
    child = spawn(binary, [], {
      stdio: ['ignore', 'inherit', 'pipe'],
      env: {
        PATH: process.env.PATH,
        RADYARD_HOST_BIN: hostHelper,
        RADYARD_TEST_REAL_HOST: path.resolve(__dirname, '../../../tools/radyard-host'),
        RADYARD_MANAGED_CONFIG: config,
        RADYARD_RADIANCE_BIN: validator,
        RADYARD_PORT: String(port),
        HF_HUB_OFFLINE: '1',
        RADYARD_GPU_PCI: '0000:01:00.0,0000:02:00.0,0000:03:00.0',
        LD_LIBRARY_PATH: process.env.LD_LIBRARY_PATH,
        RADYARD_DATA_DIR: dir,
        RADYARD_PREFLIGHT_BIN: process.env.RADYARD_TEST_PREFLIGHT || path.join(path.dirname(binary), 'preflight'),
        RADIANCE_URL: 'http://' + host + ':' + engine.address().port
      }
    })
    setupCode = watchConsole(child)
    await once(child, 'spawn')
    await expect.poll(async () => {
      if (child.exitCode !== null) throw Error('Server exited during startup')
      return fetch('http://127.0.0.1:' + port + '/health').then(r => r.ok, () => false)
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
    if (first) {
      await page.locator('[name=password_confirm]').fill(password)
      // The page must not give away the code that proves who owns the server.
      await expect(page.getByLabel('Setup code')).toHaveValue('')
      expect(await page.content()).not.toContain(setupCode())
      await page.getByLabel('Setup code').fill(setupCode())
    }
    await page.getByRole('button', { name: 'Continue' }).click()
    await expect(page.locator('.account-menu summary')).toHaveText('local-admin')
  }
  try {
    await start()
    await page.goto('/')
    await expect(page).toHaveURL(/\/setup$/)
    await signIn(true)
    for (const [label, result] of [['Load demo', 'Loaded'], ['Unload demo', 'Unloaded']]) {
      await page.getByRole('button', { name: label, exact: true }).click()
      await expect(page.getByRole('alert')).toContainText('demo · ' + result)
      await page.getByText('Return to overview').click()
      if (result === 'Loaded') {
        const models = page.locator('#fleet-models')
        await expect(models).toContainText('1 running, 1 waiting')
        await expect(models).toContainText('8 can run at once')
        await expect(models).toContainText('0.5 GiB per GPU')
        const gpus = page.locator('#fleet-gpus tbody tr')
        await expect(gpus).toHaveCount(3)
        await expect(gpus.locator('progress')).toHaveCount(3)
        await expect(gpus.first()).toContainText('0%')
        await expect(gpus.first()).toContainText('32 °C')
        await expect(gpus.last()).toContainText('Unavailable')
        await expect(page.locator('#fleet')).not.toContainText('private-test-session')
        await page.getByRole('link',{name:'demo',exact:true}).click()
        await expect(page.getByRole('heading',{name:'demo',exact:true})).toBeVisible()
        await expect(page.getByRole('row').filter({hasText:'Writing'})).toHaveCount(1)
        await expect(page.locator('#model-telemetry')).not.toContainText('private-test-session')
        const before = await page.locator('#model-sample').getAttribute('data-kv')
        await expect(page.locator('#model-sample')).not.toHaveAttribute('data-kv',before)
        await page.getByRole('button',{name:'Pause',exact:true}).click()
        await expect(page.locator('#telemetry-status')).toHaveText('Paused')
        await expect(page.getByRole('heading',{name:'Where the model is stored'})).toBeVisible()
        await page.getByRole('link',{name:'Back to Overview'}).click()

      }
    }
    expect(calls).toEqual(['/admin/models/demo/load?wait=0', '/admin/models/demo/unload'])
    await stop()
    await start()
    await page.goto('/')
    await expect(page).toHaveURL(/\/login$/)
    await signIn(false)
    await page.goto('/settings/users')
    await page.getByText('Add user', { exact: true }).click()
    await page.getByLabel('Username').fill('reviewer')
    await page.getByLabel('Password').fill(randomUUID())
    await page.getByText('Create account').click()
    await page.getByText('reviewer · Viewer').click()
    await page.locator('details[open] input[name=root]').fill('/srv/projects/reviewer')
    await page.locator('details[open] button[value=root]').click()
    await expect(page.locator('details[open] input[name=root]')).toHaveValue('/srv/projects/reviewer')
    await page.goto('/settings')
    await page.getByRole('link', { name: /Versions and hardware/ }).click()
    await expect(page.getByRole('heading', { name: 'Versions and hardware' })).toBeVisible()
    await expect(page.getByRole('heading', { name: 'Hardware', exact: true })).toBeVisible()
    await expect(page.getByRole('row', {name: /Radiance.*v2.14.0.*Current/})).toBeVisible()
    await expect(page.getByText('Test processor')).toBeVisible()
    await page.getByRole('button', {name: 'Check for updates'}).click()
    await expect(page.getByText('Last checked 2026-12-30 12:00:00 UTC')).toBeVisible()
    await page.goto('/models')
    await expect(page.getByLabel('Search Hugging Face')).toBeVisible()
    await page.getByRole('link',{name:'Library',exact:true}).click()
    await expect(page.locator('#library')).toBeVisible()
    await expect(page.getByLabel('Search Hugging Face')).toHaveCount(0)
    await expect(page.getByRole('link',{name:'Downloads',exact:true})).toHaveCount(0)
    await page.goto('/harnesses')
    await expect(page.locator('#install')).toHaveCount(0)
    await page.getByRole('article').filter({hasText: 'DeepSeek Harness'}).getByRole('link', {name: 'Assign my workspace'}).click()
    await expect(page.locator('details[open] input[name=root]')).toBeVisible()
    await expect(page.locator('details[open] summary')).toContainText('admin')
    await page.getByRole('link', {name: 'Return to harnesses'}).filter({visible: true}).click()
    await page.goto('/settings?mode=advanced')
    await page.goto('/harnesses')
    await page.getByRole('article').filter({hasText:'microPi'}).getByText('Set up harness').click()
    await expect(page.locator('#install form').first().locator('[name=harness_id]')).toHaveValue('micro-pi')
    await expect(page.locator('#install form').first().locator('[name=runtime_name]')).toHaveValue('static-go')
    await expect(page.locator('[name=approved_workspaces]')).toHaveCount(0)
    await page.goto('/presets')
    await page.locator('#studio select[name=model]').selectOption('demo')
    await page.getByLabel('Preset name').fill('team coding')
    await page.locator('[data-device]').nth(0).check()
    await page.locator('[data-device]').nth(2).check()
    await expect(page.locator('[name=cards]')).toHaveValue('0000:01:00.0, 0000:03:00.0')
    await expect(page.locator('[name=cards]')).toBeHidden()
    await expect(page.locator('#budget-status')).toHaveText('Can’t confirm that it fits yet.')
    await page.getByText('Advanced settings', {exact:true}).click()
    await page.getByText('Memory estimate', {exact:true}).click()
    await page.locator('#weights').fill('2')
    await page.locator('#cost').fill('4')
    await page.locator('#runtime').fill('128')
    await expect(page.locator('#budget-status')).toHaveText(/^Should fit\. GPU [02] has the least room\.$/)
    await expect(page.locator('.vram-bar:has(.weights)')).toHaveCount(2)
    await expect(page.locator('#budget-kv')).toHaveText('0.25 GiB')
    // Half of the 1 GiB in use belongs to the loaded model, which activation replaces.
    await expect(page.locator('.vram-bar .used').first()).toHaveAttribute('title', 'Other programs: 0.50 GiB')
    await expect(page.locator('#budget-note')).toContainText('Leaves out the models loaded now')

    await page.getByLabel('Memory kept spare per GPU').fill('96')
    await page.locator('#weights').fill('200')
    await expect(page.locator('#budget-status')).toContainText('Won’t fit.')
    await page.locator('#weights').fill('2')
    await page.getByText('Reply style', {exact:true}).click()
    await page.getByLabel('Top K').fill('40')
    await page.getByText('Engine flags', {exact:true}).click()
    await page.locator('[name=flags]').fill('tp-wire=exact')
    await page.getByText('Preview YAML').click()
    await expect(page.locator('#preview')).toContainText('gpu-headroom-mib: 96')
    await expect(page.locator('#preview')).toContainText('max-num-seqs: 8')
    await expect(page.locator('#preview')).toContainText('top-k: 40')
    await expect(page.locator('#preview')).toContainText('cards: [0, 2]')
    await page.getByText('Check with Radiance').click()
    await expect(page.locator('#preview')).toContainText('Radiance accepted the candidate for team-coding')
    expect(candidate).toContain('cards: [0, 2]')
    await page.getByLabel('When you tick several GPUs').selectOption('copies')
    await page.getByText('Preview YAML').click()
    await expect(page.locator('#preview')).toContainText('team-coding-2')
    await page.getByLabel('When you tick several GPUs').selectOption('split')
    await page.getByText('Create preset', {exact: true}).click()
    await expect(page.getByRole('heading', {name:'Preset created'})).toBeVisible()
    await page.getByText('Benchmark this preset').click()
    await expect(page.locator('[name=preset_name]')).toHaveValue('team-coding')
    await stop()
    await start()
    await page.goto('/presets')
    await signIn(false)
    await page.goto('/settings/users')
    await page.getByText('reviewer · Viewer').click()
    await expect(page.locator('details[open] input[name=root]')).toHaveValue('/srv/projects/reviewer')
    await page.goto('/presets')
    await expect(page.getByRole('button', {name:'Save changes'})).toBeHidden()
    await page.getByLabel('Editing').selectOption('team-coding')
    await page.getByText('Advanced settings', {exact:true}).click()
    await page.getByText('Memory estimate', {exact:true}).click()
    await expect(page.getByLabel('Memory kept spare per GPU')).toHaveValue('96')
    await expect(page.locator('[name=top_k]')).toHaveValue('40')
    await expect(page.locator('[name=flags]')).toHaveValue('tp-wire=exact')
    await page.getByLabel('Memory kept spare per GPU').fill('128')
    await page.getByRole('button', {name:'Save changes'}).click()
    await expect(page.getByRole('heading', {name:'Preset updated'})).toBeVisible()
    await page.goto('/presets')
    await page.getByLabel('Editing').selectOption('team-coding')
    await page.getByRole('link', {name:'Load this preset'}).click()
    await expect(page.getByLabel('Saved preset')).toHaveValue('team-coding')
    const loadPreset = page.getByRole('button', {name: 'Load preset', exact: true})
    const reviewPreset = page.getByRole('dialog', {name: 'Apply configuration changes?'})
    await loadPreset.click()
    await expect(reviewPreset).toBeVisible()
    await expect(reviewPreset).toContainText('gpu-headroom-mib: 128')
    await reviewPreset.getByRole('button', {name: 'Cancel'}).click()
    await expect(page.locator('#deploy-status')).toContainText('Cancelled before activation.')
    expect(await readFile(config,'utf8')).toContain('gpu-headroom-mib: 256')
    await loadPreset.click()
    await reviewPreset.getByRole('button', {name: 'Apply changes'}).click()
    await expect(page.locator('#deploy-status')).toContainText('Loaded · team-coding v2')
    expect(calls).toContain('/admin/models/team-coding/load?wait=1')
    expect(await readFile(config,'utf8')).toContain('gpu-headroom-mib: 128')
    expect(await readFile(config+'.previous','utf8')).toContain('gpu-headroom-mib: 256')
    const reloadCount = calls.filter(call => call === '/admin/reload').length
    await loadPreset.click()
    await expect(page.locator('#deploy-status')).toContainText('Loaded · team-coding v2')
    await expect(reviewPreset).toBeHidden()
    expect(calls.filter(call => call === '/admin/reload')).toHaveLength(reloadCount)
    expect(await readFile(config+'.previous','utf8')).toContain('gpu-headroom-mib: 256')
    const capture = spawn(binary, [], {
      env: {...process.env, RADYARD_CAPTURE_LOGS:'1', RADYARD_DATA_DIR:dir}
    })
    try {
      capture.stdin.write('INFO loaded <unsafe>\nWARN GPU 2\nERROR KV cache failed\nAuthorization: hiddenvalue\n')
      await page.goto('/settings/logs')
      await expect(page.locator('#log-lines .log-line')).toHaveCount(4)
      await expect(page.locator('#log-lines')).toContainText('[sensitive line hidden]')
      await expect(page.locator('#log-lines')).not.toContainText('hiddenvalue')
      await expect(page.locator('#log-lines unsafe')).toHaveCount(0)
      await page.context().grantPermissions(['clipboard-read','clipboard-write'])
      await page.getByRole('button', {name:'1 warning', exact:true}).click()
      await expect(page.locator('#log-lines .log-line')).toHaveCount(1)
      await page.locator('#log-copy').click()
      await expect(page.locator('#log-status')).toContainText('Copied')
      expect(await page.evaluate(() => navigator.clipboard.readText())).toMatch(/WARN GPU 2$/)
      await page.getByRole('button', {name:/^\d+ errors?$/}).click()
      await page.getByRole('button', {name:'Show lines around the latest error'}).click()
      await expect(page.locator('#log-lines .log-line')).toHaveCount(4)
      await page.locator('.log-line.ERROR input').check()
      await page.locator('#log-report').click()
      await page.locator('#log-preset').selectOption({index:1})
      await expect(page.locator('#log-text')).toHaveValue(/Saved preset team-coding.*128 MiB[\s\S]*KV cache failed/)
      await expect(page.locator('#log-text')).not.toHaveValue(/WARN GPU/)
      await page.locator('#log-final').click()
      await expect(page.locator('#log-feedback')).toContainText('Copied')
      await page.locator('#log-close').click()
      await page.locator('#engine-logs summary').click()
      await page.locator('select[name=level]').selectOption('ERROR')
      await page.getByText('Save log policy').click()
      await expect(page.locator('select[name=level]')).toHaveValue('ERROR')
    } finally {
      const done = once(capture,'exit')
      capture.stdin.end()
      expect((await done)[0]).toBe(0)
    }
    const second = spawn(binary, [], {
      env: {...process.env, RADYARD_CAPTURE_LOGS:'1', RADYARD_DATA_DIR:dir}
    })
    const exited = once(second,'exit')
    second.stdin.end('INFO omitted\nERROR memory pressure\n')
    expect((await exited)[0]).toBe(0)
    await page.reload()
    await expect(page.locator('#log-lines .log-line')).toHaveCount(1)
    await expect(page.locator('#log-lines')).toContainText('memory pressure')
    await page.locator('#log-prev').click()
    await expect(page.locator('#log-lines .log-line')).toHaveCount(5)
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
    await expect(page).toHaveURL(/\/playground$/)
    await expect(page.locator('.chat-message.assistant pre')).toHaveText('Hello <local> user')
    await expect(page.getByLabel('Prompt')).toHaveValue('')
    await page.getByRole('button', { name:'Clear messages' }).click()
    await expect(page.locator('.chat-message')).toHaveCount(0)
    await page.goto('/connect')
    await page.goto('/benchmarks')
    await page.getByLabel('Served model ID').fill('demo')
    await page.getByLabel('Configuration label').fill('team-coding')
    await page.getByLabel('Gateway API key').fill(key)
    await page.getByLabel('Measured batches').fill('2')
    await page.getByLabel('Parallel requests', {exact:true}).fill('2')
    await page.getByLabel('Compare concurrency').check()
    await page.getByLabel('I understand').check()
    await page.getByText('Run test', { exact: true }).click()
    await expect(page.locator('#runs article')).toHaveCount(2)
    await expect(page.locator('#runs')).toContainText('output tok/s')
    await expect(page.locator('#sample-status')).toContainText('Completed 6 measured requests')
    const download = page.waitForEvent('download')
    await page.locator('#export-runs').click()
    const json = await readFile(await (await download).path(),'utf8')
    expect(JSON.parse(json).map(row => row.parallel)).toEqual([1,2])
    expect(json).not.toContain(key)
    expect(json).not.toContain('sky is blue')
    expect(chats).toHaveLength(8)
    await stop()
    await start()
    await page.goto('/connect')
    await signIn(false)
    await page.goto('/connect')
    const savedKey = page.locator('.key-row').filter({hasText:'browser'})
    await expect(savedKey).toContainText('demo')
    await chat('demo')
    await expect(page.locator('.chat-message.assistant pre')).toContainText('Hello <local> user')
    await page.goto('/connect')
    await savedKey.getByRole('button', {name:'Revoke key'}).click()
    await expect(page.getByRole('heading', { name: 'API key revoked' })).toBeVisible()
    await stop()
    await start()
    await page.goto('/connect')
    await signIn(false)
    await page.goto('/connect')
    await expect(savedKey).toContainText('Revoked')
    await chat('demo')
    await expect(page.getByRole('alert')).toContainText('KeyRevoked')
    expect(chats).toHaveLength(9)
    await page.getByLabel('Gateway API key').fill('')
    await page.getByRole('button', { name:'Send through gateway' }).click()
    await expect(page.locator('.chat-message.assistant pre')).toContainText('Hello <local> user')
    expect(chats).toHaveLength(10)

    expect(chats.slice(0,1)).toEqual([{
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
    for (const path of ['/settings/logs','/settings/users','/presets','/benchmarks','/harnesses']) {
      await page.goto(path)
      expect(await page.evaluate(() => document.documentElement.scrollWidth), path).toBeLessThanOrEqual(390)
    }
    await nav.getByText('Models', { exact: true }).click()
    await page.getByLabel('Search Hugging Face').fill('demo')
    await page.getByRole('button', { name: 'Search', exact: true }).click()
    await expect(page.getByRole('alert')).toContainText('Model search failed')
    await expect(page.getByLabel('Search Hugging Face')).toHaveValue('demo')
    await page.locator('.account-menu summary').click()
    await page.getByRole('button', { name: 'Log out' }).click()
    await expect(page).toHaveURL(/\/login$/)
  } finally {
    await stop()
    engine.close()
    await rm(dir, { recursive: true, force: true })
  }
})
