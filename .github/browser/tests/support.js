// Radyard prints the setup code only on the server's own console, so the tests read it there.
function watchConsole(child) {
  let output = ''
  child.stderr.setEncoding('utf8')
  child.stderr.on('data', text => {
    output += text
    process.stderr.write(text)
  })
  return () => output.match(/^Setup code: (\S+)$/m)?.[1]
}

module.exports = { watchConsole }
