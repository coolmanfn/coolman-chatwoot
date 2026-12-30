import { flushPromises, mount, RouterLinkStub } from '@vue/test-utils';
import ReportsAPI from 'dashboard/api/reports';
import ParticipationReport from '../ParticipationReport.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

const entry = {
  id: 1,
  name: 'Support',
  outgoing_messages_count: 4,
  unique_conversations_count: 2,
};

const render = () =>
  mount(ParticipationReport, {
    props: { from: 10, to: 20, type: 'inbox' },
    global: {
      mocks: { $route: { query: {} } },
      stubs: {
        ParticipationTrend: true,
        RouterLink: RouterLinkStub,
        Spinner: true,
        Button: true,
      },
    },
  });

describe('ParticipationReport', () => {
  afterEach(() => vi.restoreAllMocks());

  it('compares rows on the scale of each metric, with calls only when supplied', async () => {
    vi.spyOn(ReportsAPI, 'getParticipation')
      .mockResolvedValueOnce({
        data: [entry, { ...entry, id: 2, outgoing_messages_count: 1 }],
      })
      .mockResolvedValueOnce({ data: [{ ...entry, answered_calls_count: 0 }] });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.findAll('rect').map(bar => bar.attributes('width'))).toEqual(
      ['100%', '100%', '25%', '100%']
    );
    expect(wrapper.text()).not.toContain('ANSWERED');
    await wrapper.setProps({ to: 30 });
    await flushPromises();
    expect(wrapper.text()).toContain('ANSWERED');
    expect(wrapper.findAll('td').map(cell => cell.text())).toEqual([
      '4',
      '2',
      '0',
    ]);
  });

  it('discards data from an older period if it arrives last', async () => {
    let completeFirst;
    vi.spyOn(ReportsAPI, 'getParticipation')
      .mockReturnValueOnce(
        new Promise(resolve => {
          completeFirst = resolve;
        })
      )
      .mockResolvedValueOnce({ data: [entry] });
    const wrapper = render();
    await wrapper.setProps({ from: 12 });
    await flushPromises();
    completeFirst({ data: [] });
    await flushPromises();
    expect(wrapper.text()).toContain('Support');
  });
});

it('shows Zadarma bars including unmapped rows without inventing message counts or agent links', async () => {
  const calls = {
    zadarma_answered: 2,
    zadarma_outgoing: 4,
    zadarma_connected: 3,
    zadarma_callbacks: 1,
  };
  vi.spyOn(ReportsAPI, 'getParticipation').mockResolvedValue({
    data: [
      { ...entry, ...calls },
      {
        id: null,
        unmapped: true,
        extension: '105',
        ...calls,
        zadarma_outgoing: 8,
      },
    ],
  });
  const wrapper = render();
  await flushPromises();
  expect(wrapper.text()).toContain('ZD_CALLBACKS');
  expect(wrapper.findAllComponents(RouterLinkStub)).toHaveLength(1);
  expect(wrapper.findAll('tbody tr')[1].text()).toContain('105');
  expect(wrapper.findAll('rect')[3].attributes('width')).toBe('50%');
  expect(
    wrapper
      .findAll('tbody tr')[1]
      .findAll('td')
      .map(x => x.text())
  ).toEqual([
    'PARTICIPATION_REPORT.NOT_APPLICABLE',
    'PARTICIPATION_REPORT.NOT_APPLICABLE',
    '2',
    '8',
    '3',
    '1',
  ]);
});
