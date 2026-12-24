import { enableAutoUnmount, mount } from '@vue/test-utils'
import { useDebounceFn, watchDebounced } from '@vueuse/core'
import { debounce } from 'lodash-es'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { h, onBeforeUnmount, ref } from 'vue'

enableAutoUnmount(afterEach)
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms))
const search = vi.fn()

// A form that looks something up 100 ms after the last change.
const form = (setup) => ({
  setup() {
    const onInput = setup()
    return () => h('input', { onInput })
  },
})
const leaky = form(() => debounce(() => search(), 100))
const fixed = form(() => {
  const lookup = debounce(() => search(), 100)
  onBeforeUnmount(() => lookup.cancel())
  return lookup
})

// SLOW stands for a busy build machine.
const slow = Number(process.env.SLOW || 0)
describe.each([['leaky', leaky], ['fixed', fixed]])('%s form', (_, component) => {
  it('test A fills in the form and ends', async () => {
    await mount(component).find('input').setValue('600')
  })
  it('test B expects no lookup', async () => {
    search.mockClear()
    mount(component)
    await wait(slow)
    expect(search).not.toHaveBeenCalled()
    await wait(150)
  })
})

// Does the call still go out after the component is gone?
describe.runIf(!slow)('after unmount', () => {
  it.each([
    ['lodash debounce', () => debounce(() => search(), 100), 1],
    ['VueUse useDebounceFn', () => useDebounceFn(() => search(), 100), 1],
    ['VueUse watchDebounced', () => {
      const text = ref('')
      watchDebounced(text, () => search(), { debounce: 100 })
      return (event) => { text.value = event.target.value }
    }, 1],
  ])('%s still calls', async (name, setup, calls) => {
    search.mockClear()
    const wrapper = mount(form(setup))
    await wrapper.find('input').setValue('600')
    wrapper.unmount()
    await wait(150)
    console.log(`${name}: ${search.mock.calls.length} call(s) after unmount`)
    expect(search).toHaveBeenCalledTimes(calls)
  })
})
