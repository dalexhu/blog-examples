import tseslint from 'typescript-eslint'

// The configuration of the first project, which knows nothing about .vue files.
export default tseslint.config(tseslint.configs.recommended, { rules: { 'no-debugger': 'error' } })
