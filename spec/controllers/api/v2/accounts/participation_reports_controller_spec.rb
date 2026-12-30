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
end
