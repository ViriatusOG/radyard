const { defineConfig } = require('@playwright/test')

module.exports = defineConfig({
  testDir: './tests',
  workers: 1,
  timeout: 60000,
  use: {
    baseURL: 'http://127.0.0.1:' + (process.env.RADYARD_PORT || '8080'),
    channel: process.env.RADYARD_BROWSER_CHANNEL || undefined,
    screenshot: 'off'
  }
})
