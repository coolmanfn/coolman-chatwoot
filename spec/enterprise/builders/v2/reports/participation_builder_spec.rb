require 'rails_helper'

RSpec.describe V2::Reports::ParticipationBuilder do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, inbox: inbox, account: account) }
  let(:range) { 1.day.ago...1.day.from_now }
  let(:attributes) { { conversation: conversation, accepted_by_agent: agent, status: 'completed' } }

  it 'counts confirmed incoming answers for both providers, excluding claims, declines and outbound calls' do
    create(:call, **attributes, started_at: Time.current)
    create(:call, **attributes, meta: { accepted_broadcast_at: Time.current.to_i })
    create(:call, **attributes, provider: :whatsapp)
    create(:call, **attributes)
    create(:call, **attributes, direction: :outgoing, started_at: Time.current)
    create(:call, **attributes, provider: :whatsapp, status: 'rejected')
    create(:call, **attributes, started_at: Time.current, created_at: 2.days.ago)

    %w[agent inbox].each do |dimension|
      builder = described_class.new(account: account, dimension: dimension, range: range)
      trend = builder.trend(interval: 'day', zone: 'UTC', entity_id: nil)
      expect(trend[:totals][:answered_calls_count]).to eq(3)
      rows = builder.build
      expect(rows).to contain_exactly(include(answered_calls_count: 3, outgoing_messages_count: 0))
    end
  end
end
