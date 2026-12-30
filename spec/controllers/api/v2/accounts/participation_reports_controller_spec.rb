require 'rails_helper'

RSpec.describe Api::V2::Accounts::ParticipationReportsController, type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, :administrator, account: account) }
  let(:author) { create(:user, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, inbox: inbox, account: account, assignee: admin) }
  let(:path) { "/api/v2/accounts/#{account.id}/reports/participation" }
  let(:start_time) { 1.week.ago.beginning_of_day }
  let(:params) { { group_by: 'agent', since: start_time.to_i, until: (start_time + 1.day).to_i } }
  let(:message) { { account: account, conversation: conversation, message_type: :outgoing, sender: author, created_at: start_time } }

  it 'counts by author, deduplicates conversations over the period and includes inactive members' do
    create_list(:message, 2, **message)
    create(:message, **message, private: true)
    create(:message, **message, content_type: :voice_call)
    create(:message, **message, status: :failed)
    create(:message, **message, created_at: start_time + 1.day)
    create(:message, **message, created_at: start_time - 1.second)
    create(:message, **message, conversation: create(:conversation, account: account))
    create(:message, message_type: :outgoing, sender: author, created_at: start_time)

    get path, params: params, headers: admin.create_new_auth_token

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to contain_exactly(
      include('id' => author.id, 'outgoing_messages_count' => 3, 'unique_conversations_count' => 2),
      include('id' => admin.id, 'outgoing_messages_count' => 0, 'unique_conversations_count' => 0)
    )
  end

  it 'counts the same conversation once per inbox even when two agents reply' do
    create(:message, **message)
    create(:message, **message, sender: admin)
    create(:message, **message, message_type: :incoming, sender: conversation.contact)
    unused = create(:inbox, account: account)

    get path, params: params.merge(group_by: 'inbox'), headers: admin.create_new_auth_token

    expect(response.parsed_body).to contain_exactly(
      include('id' => conversation.inbox_id, 'outgoing_messages_count' => 2, 'unique_conversations_count' => 1),
      include('id' => unused.id, 'outgoing_messages_count' => 0, 'unique_conversations_count' => 0)
    )
  end

  it 'enforces report permission' do
    get path, params: params, headers: author.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
  end

  it 'rejects invalid dates, reversed ranges and unsupported dimensions' do
    [{ since: 'bad' }, { until: start_time.to_i }, { group_by: 'team' }].each do |invalid|
      get path, params: params.merge(invalid), headers: admin.create_new_auth_token
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'calendar trends' do
    let(:start_time) { Time.utc(2026, 3, 28, 23) }
    let(:trend) { params.merge(interval: 'day', time_zone: 'Europe/Berlin', until: Time.utc(2026, 4, 1, 22).to_i) }

    def fetch_trend(**options)
      get path, params: trend.merge(options), headers: admin.create_new_auth_token
      expect(response).to have_http_status(:ok)
      response.parsed_body
    end

    it 'keeps local midnights across DST, zero days and unique tickets across days and authors' do
      create(:message, **message)
      create(:message, **message, created_at: start_time + 23.hours)
      create(:message, **message, sender: admin, created_at: start_time + 23.hours)
      create(:message, **message, created_at: start_time + 3.days, private: true)
      create(:message, **message, created_at: start_time + 3.days, status: :failed)
      create(:message, **message, created_at: Time.utc(2026, 4, 1, 22))
      data = fetch_trend
      expect(data['points'].pluck('date')).to eq(%w[2026-03-29 2026-03-30 2026-03-31 2026-04-01])
      expect(data['points'].pluck('outgoing_messages_count')).to eq([1, 2, 0, 0])
      expect(data['points'].pluck('unique_conversations_count')).to eq([1, 1, 0, 0])
      expect(data['totals']).to include('outgoing_messages_count' => 3, 'unique_conversations_count' => 1)
      expect(fetch_trend(entity_id: author.id)['points'].pluck('outgoing_messages_count')).to eq([1, 1, 0, 0])
    end

    it 'clips partial weeks and months, starting weeks on Monday and counting once per inbox and bucket' do
      create(:message, **message)
      create(:message, **message, sender: admin, created_at: start_time + 2.days)
      create(:message, **message, created_at: start_time + 3.days)
      create(:message, **message, conversation: create(:conversation, account: account))
      weekly = fetch_trend(group_by: 'inbox', entity_id: inbox.id, interval: 'week')
      expect(weekly['points'].pluck('date')).to eq(%w[2026-03-23 2026-03-30])
      expect(weekly['points'].pluck('outgoing_messages_count')).to eq([1, 2])
      monthly = fetch_trend(group_by: 'inbox', entity_id: inbox.id, interval: 'month')
      expect(monthly['points'].pluck('date')).to eq(%w[2026-03-01 2026-04-01])
      expect(monthly['points'].pluck('outgoing_messages_count')).to eq([2, 1])
      expect(monthly['points'].pluck('unique_conversations_count')).to eq([1, 1])
      expect(monthly['totals']['unique_conversations_count']).to eq(1)
    end

    it 'rejects invalid grouping, zones, identifiers and foreign entities' do
      [{ interval: 'hour' }, { until: (start_time + 20.years).to_i }, { time_zone: 'Not/AZone' }, { entity_id: '0' },
       { entity_id: ['1'] }].each do |invalid|
        get path, params: trend.merge(invalid), headers: admin.create_new_auth_token
        expect(response).to have_http_status(:unprocessable_entity)
      end
      get path, params: trend.merge(entity_id: create(:user).id), headers: admin.create_new_auth_token
      expect(response).to have_http_status(:not_found)
    end
  end
end
