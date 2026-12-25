import { mount, flushPromises } from '@vue/test-utils'
import { ElForm, ElFormItem, ElInput } from 'element-plus'
import { expect, it, vi } from 'vitest'
import { h, reactive, ref } from 'vue'

const ruleRan = vi.fn()

const mountForm = () => {
  const model = reactive({ depth: '' })
  const form = ref()
  const item = ref()
  const onSave = vi.fn()
  const mustBeNumber = (_rule, value, done) => {
    ruleRan(value)
    done(Number.isFinite(Number(value)) ? undefined : new Error('Must be a number'))
  }
  const save = async () => {
    if (await form.value.validate().catch(() => false)) onSave()
  }
  const wrapper = mount(() =>
    h(ElForm, { ref: form, model }, () =>
      h(ElFormItem, { ref: item, prop: 'depth', rules: { validator: mustBeNumber, trigger: 'blur' } }, () =>
        h(ElInput, { modelValue: model.depth, 'onUpdate:modelValue': (v) => (model.depth = v) })
      )
    )
  )
  const enter = async (text) => {
    await wrapper.find('input').setValue(text)
    await wrapper.find('input').trigger('focus')
    await wrapper.find('input').trigger('blur')
    await flushPromises()
    await new Promise((resolve) => setTimeout(resolve, 150)) // the message is debounced
  }
  return { wrapper, item, enter, save, onSave }
}

it('"12" shows no error', async () => {
  const { wrapper, enter } = mountForm()
  await enter('12')
  expect(wrapper.text()).not.toContain('Must be a number')
})

it('"abc" is not saved', async () => {
  const { enter, save, onSave } = mountForm()
  await enter('abc')
  await save()
  expect(onSave).not.toHaveBeenCalled()
})

it('"abc" shows the error', async () => {
  const { wrapper, enter } = mountForm()
  await enter('abc')
  expect(wrapper.text()).toContain('Must be a number')
})

it('"12" is saved', async () => {
  const { enter, save, onSave } = mountForm()
  await enter('12')
  await save()
  expect(onSave).toHaveBeenCalledOnce()
})

it('"12" is valid when only this field is checked', async () => {
  const { item, enter } = mountForm()
  await enter('12')
  expect(await item.value.validate('blur', () => {})).toBe(true)
})

it('the rule was called', () => {
  expect(ruleRan).toHaveBeenCalled()
})
