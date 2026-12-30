import { flushPromises, shallowMount } from '@vue/test-utils';
import { createStore } from 'vuex';
import EditAgent from '../EditAgent.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));

const setup = (zadarmaExtensions = { default: ['010'] }) => {
  const store = createStore({
    getters: {
      'agents/getUIFlags': () => ({}),
      'customRole/getCustomRoles': () => [],
    },
  });
  const dispatch = vi.spyOn(store, 'dispatch').mockResolvedValue({});
  const wrapper = shallowMount(EditAgent, {
    props: {
      id: 9,
      name: 'Agent',
      type: 'agent',
      availability: 'online',
      zadarmaExtensions,
    },
    global: {
      plugins: [store],
      mocks: { $t: key => key },
      stubs: { 'woot-modal-header': true },
    },
  });
  const submit = async () => {
    await wrapper.get('form').trigger('submit');
    await flushPromises();
  };
  const input = wrapper.get('input[name="zadarma_extension"]');
  return { wrapper, dispatch, submit, input };
};

describe('Agent PBX extension', () => {
  it('preserves leading zeros and omits unchanged settings', async () => {
    const { input, dispatch, submit } = setup();
    expect(input.element.value).toBe('010');
    await submit();
    expect(dispatch.mock.calls[0][1]).not.toHaveProperty('zadarma_extension');
  });

  it('can connect or disconnect a single selected line', async () => {
    const { wrapper, dispatch, input, submit } = setup({
      default: ['010'],
      office: ['002'],
    });
    await wrapper.get('select').setValue('1');
    expect(input.element.value).toBe('002');
    await input.setValue('');
    await submit();
    expect(dispatch).toHaveBeenCalledWith(
      'agents/update',
      expect.objectContaining({
        zadarma_pbx_id: 'office',
        previous_zadarma_extension: '002',
        zadarma_extension: null,
      })
    );
    expect(wrapper.emitted('close')).toHaveLength(1);
  });

  it('validates digits and displays a conflict without discarding changes', async () => {
    const { wrapper, dispatch, input, submit } = setup({ default: [] });
    await input.setValue('abc');
    await submit();
    await input.setValue('1234567');
    await submit();
    expect(dispatch).not.toHaveBeenCalled();
    dispatch.mockRejectedValueOnce({
      response: { data: { error: 'zadarma_extension_conflict' } },
    });
    await input.setValue('012');
    await submit();
    expect(dispatch.mock.calls[0][1].zadarma_extension).toBe('012');
    expect(wrapper.emitted('close')).toBeUndefined();
    expect(wrapper.get('[role=alert]').text()).toContain('CONFLICT');
    await input.setValue('013');
    expect(wrapper.find('[role=alert]').exists()).toBe(false);
  });
});
