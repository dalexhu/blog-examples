import tseslint from 'typescript-eslint'

// The rules that count: the commit hook and CI use this file.
export default tseslint.config(tseslint.configs.recommended, {
  rules: { 'no-console': 'warn', 'no-debugger': 'error' }
})
