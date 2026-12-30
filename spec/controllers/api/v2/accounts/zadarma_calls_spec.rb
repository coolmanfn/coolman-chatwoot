require 'rails_helper'

RSpec.describe 'Zadarma statistics', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, :administrator, account: account) }
  let(:agent) { create(:user, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:root) { "/api/v2/accounts/#{account.id}/reports" }
  let(:secret) { SecureRandom.hex(24) }
  let(:headers) { { 'api_access_token' => admin.access_token.token, 'X-Zadarma-Token' => secret } }
  let(:start) { 1.day.ago.beginning_of_day.to_i }
  let(:payload) do
    { pbx_call_id: 'a' * 64, started_at: start, revision: 1, extension: '101', inbox_id: inbox.id, agent_id: nil,
      direction: 'incoming', disposition: 'answered', voicemail: false, callback_of: nil }
  end

  around { |example| with_modified_env("ZADARMA_REPORT_TOKEN_#{account.id}" => secret) { example.run } }

  def submit(**changes)
    post "#{root}/zadarma_calls", params: payload.merge(changes), headers: headers, as: :json
  end

  def report(group)
    get "#{root}/participation", params: { since: start, until: start + 3600, group_by: group }, headers: admin.create_new_auth_token
    expect(response).to have_http_status(:ok)
    response.parsed_body
  end

  it 'requires API authentication, account membership and a separate per-account secret' do
    post "#{root}/zadarma_calls", params: payload, headers: headers.except('X-Zadarma-Token'), as: :json
    expect(response).to have_http_status(:forbidden)
    post "#{root}/zadarma_calls", params: payload, headers: headers.merge('api_access_token' => create(:user).access_token.token), as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(account.zadarma_calls).to be_empty
  end

  it 'rejects foreign identifiers, invalid payloads and unverified callbacks' do
    [{ inbox_id: create(:inbox).id }, { agent_id: create(:user).id }, { extension: 'not a number' }, { voicemail: 'false' },
     { direction: 'outgoing', callback_of: 'b' * 64 }, { started_at: 'yesterday' }, { phone: 'private' }].each do |changes|
      submit(**changes)
      expect(response).to have_http_status(:unprocessable_entity)
    end
    expect(account.zadarma_calls).to be_empty
  end

  it 'deduplicates, ignores older revisions, and filters out voicemail and the end boundary' do
    submit
    expect(response).to have_http_status(:no_content)
    submit
    submit(revision: 2, voicemail: true)
    submit
    expect(account.zadarma_calls.sole).to be_voicemail
    submit(pbx_call_id: 'b' * 64, extension: '')
    submit(pbx_call_id: 'c' * 64, started_at: start + 3600)
    expect(report('inbox').first['zadarma_answered']).to eq(0)
  end

  it 'shows unmapped extensions and lets an administrator resolve them without reimporting' do
    submit
    expect(report('agent')).to include(include('extension' => '101', 'unmapped' => true, 'zadarma_answered' => 1))
    get "#{root}/zadarma_extensions", headers: admin.create_new_auth_token
    expect(response.parsed_body).to eq([{ 'extension' => '101', 'agent_id' => nil }])
    params = { extension: '101', agent_id: agent.id }
    put "#{root}/zadarma_extensions", params: params, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
    put "#{root}/zadarma_extensions", params: params.merge(agent_id: create(:user).id), headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:not_found)
    put "#{root}/zadarma_extensions", params: params, headers: admin.create_new_auth_token, as: :json
    expect(report('agent')).to include(include('id' => agent.id, 'zadarma_answered' => 1))
    put "#{root}/zadarma_extensions", params: params.merge(agent_id: nil), headers: admin.create_new_auth_token, as: :json
    expect(account.zadarma_extensions.active).to be_empty
    expect(report('agent')).to include(include('id' => agent.id, 'zadarma_answered' => 1))
  end

  it 'keeps ordinary outbound calls distinct from linked retries by operator and inbox' do
    submit(disposition: 'cancel', started_at: start - 10)
    submit(direction: 'outgoing', pbx_call_id: 'b' * 64, agent_id: agent.id, callback_of: payload[:pbx_call_id])
    expect(response).to have_http_status(:no_content)
    submit(direction: 'outgoing', pbx_call_id: 'c' * 64, agent_id: agent.id, disposition: 'busy')
    submit(direction: 'outgoing', pbx_call_id: 'd' * 64, inbox_id: nil, extension: '')
    expected = { 'zadarma_answered' => 0, 'zadarma_outgoing' => 2, 'zadarma_connected' => 1, 'zadarma_callbacks' => 1 }
    expect(report('agent')).to include(include(expected.merge('id' => agent.id)))
    expect(report('inbox')).to include(include(expected.merge('id' => inbox.id)), include('unmapped' => true, 'zadarma_outgoing' => 1))
  end

  it 'groups by call start, distinguishes mappings and includes confirmed callbacks and empty days' do
    submit(disposition: 'cancel', started_at: start - 10)
    submit(pbx_call_id: 'b' * 64, agent_id: agent.id, direction: 'outgoing', callback_of: payload[:pbx_call_id])
    submit(pbx_call_id: 'c' * 64, direction: 'outgoing', disposition: 'busy')
    submit(pbx_call_id: 'd' * 64, started_at: start + 1.day.to_i)
    submit(pbx_call_id: 'e' * 64, voicemail: true)
    query = { since: start, until: start + 3.days.to_i, interval: 'day', time_zone: 'UTC', group_by: 'agent' }
    get "#{root}/participation", params: query, headers: admin.create_new_auth_token
    expect(response.parsed_body['totals']).to include('zadarma_answered' => 1, 'zadarma_outgoing' => 2, 'zadarma_connected' => 1,
                                                      'zadarma_callbacks' => 1)
    get "#{root}/participation", params: query.merge(entity_id: agent.id), headers: admin.create_new_auth_token
    expect(response.parsed_body['points'].pluck('zadarma_outgoing')).to eq([1, 0, 0])
    expect(response.parsed_body['points'].pluck('zadarma_answered')).to eq([0, 0, 0])
    get "#{root}/participation", params: query.merge(group_by: 'inbox', entity_id: inbox.id), headers: admin.create_new_auth_token
    expect(response.parsed_body['points'].pluck('zadarma_answered')).to eq([0, 1, 0])
    expect(response.parsed_body['points'].pluck('zadarma_callbacks')).to eq([1, 0, 0])
  end
end
