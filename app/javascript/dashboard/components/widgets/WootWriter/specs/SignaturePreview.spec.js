import { mount } from '@vue/test-utils';
import { appendSignature } from 'dashboard/helper/editorHelper';
import SignaturePreview from '../SignaturePreview.vue';

describe('SignaturePreview', () => {
  it('shows the signature in the outgoing draft and hides it after removal', async () => {
    const signature = 'Regards, **Support**';
    const channelType = 'Channel::Email';
    const wrapper = mount(SignaturePreview, {
      props: {
        signature,
        channelType,
        body: appendSignature('Hi', signature, channelType),
      },
      global: {
        mocks: { $t: key => key },
        directives: {
          dompurifyHtml: (el, binding) => {
            el.textContent = binding.value;
          },
        },
      },
    });
    expect(wrapper.get('details').text()).toContain('Support');
    expect(wrapper.get('details').text()).not.toContain('Hi');
    await wrapper.setProps({ body: 'Hi' });
    expect(wrapper.get('details').isVisible()).toBe(false);
  });
});
