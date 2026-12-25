// Waits until SonarQube is up, then creates a token with the default account of a new installation.
const up = async () => {
  try {
    return (await (await fetch(`${process.env.HOST}/api/system/status`)).json()).status === 'UP'
  } catch {
    return false
  }
}
for (let i = 0; !(await up()); i++) {
  if (i > 120) throw new Error('SonarQube did not start')
  await new Promise((r) => setTimeout(r, 1000))
}
const headers = { authorization: `Basic ${btoa('admin:admin')}` }
const answer = await fetch(`${process.env.HOST}/api/user_tokens/generate?name=demo`, { method: 'POST', headers })
console.log((await answer.json()).token)
