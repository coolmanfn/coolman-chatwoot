import { mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import FolderSharing from '../FolderSharing.vue';

describe('FolderSharing', () => {
  it('excludes the owner and clears selected recipients when switching to everyone and back', async () => {
    const store = createStore({
      getters: {
        getCurrentUserID: () => 1,
        'agents/getAgents': () => [
          { id: 1, name: 'Owner' },
          { id: 2, name: 'Alex' },
        ],
      },
    });
    const wrapper = mount(FolderSharing, {
      props: {
        modelValue: { shared_with_all: false, shared_agent_ids: [] },
        'onUpdate:modelValue': modelValue => wrapper.setProps({ modelValue }),
      },
      global: { plugins: [store], mocks: { $t: key => key } },
    });
    expect(wrapper.text()).not.toContain('Owner');
    await wrapper.get('input[value="2"]').setValue(true);
    expect(wrapper.props('modelValue').shared_agent_ids).toEqual([2]);
    await wrapper.get('input').setValue(true);
    expect(wrapper.props('modelValue')).toEqual({
      shared_with_all: true,
      shared_agent_ids: [],
    });
    expect(wrapper.text()).not.toContain('Alex');
    await wrapper.get('input').setValue(false);
    expect(wrapper.get('input[value="2"]').element.checked).toBe(false);
  });
});
