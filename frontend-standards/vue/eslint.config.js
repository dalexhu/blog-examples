import tseslint from 'typescript-eslint'
import vue from 'eslint-plugin-vue'

const message = 'Import a feature through its index.ts.'

export default tseslint.config(
  tseslint.configs.recommended,
  vue.configs['flat/essential'],
  { files: ['**/*.vue'], languageOptions: { parserOptions: { parser: tseslint.parser } } },
  {
    files: ['**/*.{ts,vue}'],
    rules: {
      'no-debugger': 'error',
      'vue/no-undef-components': 'error',
      'vue/component-name-in-template-casing': ['error', 'PascalCase'],
      'vue/define-props-declaration': ['error', 'type-based'],

      // Another feature: only '@/features/<name>'. No '../', so nothing leaves its folder unseen.
      'no-restricted-imports': [
        'error',
        { patterns: [{ group: ['@/features/*/*', '../*'], message }] }
      ],
      // no-restricted-imports does not look at import('...').
      'no-restricted-syntax': [
        'error',
        { selector: 'ImportExpression[source.value=/^(@.features.[^.]+?[/]|[.][.])/]', message }
      ]
    }
  },
  {
    // shared/ is at the bottom and knows no feature.
    files: ['src/shared/**/*.{ts,vue}'],
    rules: {
      'no-restricted-imports': [
        'error',
        {
          patterns: [
            { group: ['@/features/**', '../*'], message: 'shared/ must not use a feature.' }
          ]
        }
      ]
    }
  }
)
