// demo.mjs runs the same tests twice and passes the options that differ.
const options = new Function(`return (${process.env.TEST_OPTIONS ?? '{}'})`)()
export default { test: { environment: 'happy-dom', ...options } }
