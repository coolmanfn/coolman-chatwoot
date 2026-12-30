import { flushPromises, mount } from '@vue/test-utils';
import ReportsAPI from 'dashboard/api/reports';
import ParticipationTrend from '../ParticipationTrend.vue';
import BarChart from 'shared/components/charts/BarChart.vue';

vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key, locale: { value: 'ru' } }),
}));

const totals = {
  outgoing_messages_count: 3,
  unique_conversations_count: 1,
  zadarma_callbacks: 2,
};
const data = {
  totals,
  points: [
    { ...totals, date: '2026-01-31', outgoing_messages_count: 1 },
    {
      ...totals,
      date: '2026-02-01',
      outgoing_messages_count: 2,
      zadarma_callbacks: 0,
    },
  ],
};

const render = () =>
  mount(ParticipationTrend, {
    props: {
      from: 1769817600,
      to: 1769990399,
      type: 'agent',
      entities: [{ id: 7, name: 'Anna' }],
      metrics: Object.keys(totals).map(key => ({ key, label: key })),
    },
    global: { stubs: { Spinner: true, Button: true } },
  });

describe('ParticipationTrend', () => {
  afterEach(() => vi.restoreAllMocks());

  it('renders the actual chart and uses server period totals when switching metrics locally', async () => {
    const request = vi
      .spyOn(ReportsAPI, 'getParticipationTrend')
      .mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    const chart = wrapper.getComponent(BarChart);
    expect(chart.find('svg').exists()).toBe(true);
    expect(chart.props('data').series[0].data).toEqual([1, 2]);
    const buttons = wrapper.findAll('button');
    expect(buttons[4].text()).toContain('unique_conversations_count1');
    await buttons[4].trigger('click');
    expect(chart.props('data').series[0].data).toEqual([1, 1]);
    await buttons[5].trigger('click');
    expect(chart.props('data').series[0].data).toEqual([2, 0]);
    expect(request).toHaveBeenCalledTimes(1);
  });

  it('filters by entity and ignores stale responses across calendar intervals', async () => {
    let resolveWeek;
    const request = vi
      .spyOn(ReportsAPI, 'getParticipationTrend')
      .mockResolvedValueOnce({ data })
      .mockReturnValueOnce(
        new Promise(resolve => {
          resolveWeek = resolve;
        })
      )
      .mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    await wrapper.findAll('button')[1].trigger('click');
    await wrapper.findAll('button')[2].trigger('click');
    await wrapper.get('select').setValue('7');
    await flushPromises();
    expect(request.mock.calls[1][0].signal.aborted).toBe(true);
    expect(request.mock.calls.at(-1)[0]).toMatchObject({
      entityId: 7,
      interval: 'month',
      type: 'agent',
    });
    resolveWeek({ data: { points: [], totals: {} } });
    await flushPromises();
    expect(
      wrapper.getComponent(BarChart).props('data').categories
    ).toHaveLength(2);
  });

  it('allows retrying a failed request without refreshing the page', async () => {
    vi.spyOn(ReportsAPI, 'getParticipationTrend')
      .mockRejectedValueOnce(new Error())
      .mockResolvedValueOnce({ data });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.get('[role=alert]').text()).toContain(
      'REPORT.DATA_FETCHING_FAILED'
    );
    await wrapper.get('button-stub').trigger('click');
    await flushPromises();
    expect(wrapper.findComponent(BarChart).exists()).toBe(true);
  });
});
