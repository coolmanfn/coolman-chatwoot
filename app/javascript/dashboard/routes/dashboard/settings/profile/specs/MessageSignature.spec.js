import { shallowMount } from '@vue/test-utils';
import { createStore } from 'vuex';
import Editor from 'dashboard/components/widgets/WootWriter/Editor.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import MessageSignature from '../MessageSignature.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

describe('MessageSignature', () => {
  it('edits only the selected inbox and restores the latest default on switching back', async () => {
    const store = createStore({
      getters: {
        getCurrentAccountId: () => '8',
        getCurrentUser: () => ({
          available_name: 'Agent',
          inbox_identities: {
            1: { signature: 'Sales', friendly_name: 'Alex' },
          },
        }),
        'inboxes/getInboxes': () => [
          { id: 1, name: 'Email', channel_type: 'Channel::Email' },
          { id: 2, name: 'SMS', channel_type: 'Channel::Sms' },
        ],
      },
    });
    const wrapper = shallowMount(MessageSignature, {
      props: { messageSignature: 'Default' },
      global: { plugins: [store], mocks: { $t: key => key } },
    });
    const select = wrapper.get('select');
    const signature = () => wrapper.getComponent(Editor).props('modelValue');
    expect(signature()).toBe('Default');
    await wrapper.setProps({ messageSignature: 'New default' });
    await select.setValue('1');
    expect(signature()).toBe('Sales');
    expect(wrapper.getComponent(Input).props('modelValue')).toBe('Alex');
    wrapper.getComponent(Input).vm.$emit('update:modelValue', ' Alex S. ');
    await wrapper.get('form').trigger('submit');
    expect(wrapper.emitted('updateSignature')[0]).toEqual([
      'Sales',
      {
        account_id: 8,
        inbox_id: 1,
        signature: 'Sales',
        friendly_name: 'Alex S.',
      },
    ]);
    await select.setValue('2');
    expect(signature()).toBe('');
    expect(wrapper.findComponent(Input).exists()).toBe(false);
    await select.setValue('');
    expect(signature()).toBe('New default');
    await wrapper.get('form').trigger('submit');
    expect(wrapper.emitted('updateSignature')[1]).toEqual(['New default']);
  });
});
