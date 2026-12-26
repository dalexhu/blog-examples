import strict from './eslint.config.js'

// While writing: the same rules, but nothing stops you.
export default [
  ...strict,
  { rules: { 'no-console': 'off', 'no-debugger': 'warn', '@typescript-eslint/no-explicit-any': 'off' } }
]
