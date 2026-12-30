import { flushPromises, mount } from '@vue/test-utils';
import ReportsAPI from 'dashboard/api/reports';
import ZadarmaExtensions from '../ZadarmaExtensions.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

it('edits observed extensions and refreshes the report only after saving', async () => {
  vi.spyOn(ReportsAPI, 'getZadarmaExtensions').mockResolvedValue({
    data: [{ extension: '105', agent_id: null, pbx_id: 'office' }],
  });
  const save = vi
    .spyOn(ReportsAPI, 'setZadarmaExtension')
    .mockRejectedValueOnce(new Error())
    .mockResolvedValueOnce({});
  const wrapper = mount(ZadarmaExtensions, {
    props: { agents: [{ id: 7, name: 'Agent' }] },
    global: { stubs: { Button: { template: '<button />' } } },
  });
  await wrapper.get('button').trigger('click');
  await flushPromises();
  await wrapper.get('select').setValue('7');
  await wrapper.findAll('button')[1].trigger('click');
  await flushPromises();
  expect(wrapper.get('[role=alert]').exists()).toBe(true);
  expect(wrapper.emitted('saved')).toBeUndefined();
  await wrapper.findAll('button')[1].trigger('click');
  await flushPromises();
  expect(save).toHaveBeenCalledWith('105', 7, 'office');
  expect(wrapper.emitted('saved')).toHaveLength(1);
  vi.restoreAllMocks();
});
