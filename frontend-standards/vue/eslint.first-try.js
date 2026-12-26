import strict from './eslint.config.js'

// The folder rule as most people write it first: static imports with the alias.
export default [
  ...strict,
  {
    files: ['src/features/**/*.{ts,vue}'],
    rules: {
      'no-restricted-imports': ['error', { patterns: ['@/features/*/*'] }],
      'no-restricted-syntax': 'off'
    }
  }
]
