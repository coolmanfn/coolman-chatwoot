require 'rails_helper'

RSpec.describe 'Agent Zadarma extensions', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, :administrator, account: account) }
  let(:agent) { create(:user, account: account) }
  let(:other) { create(:user, account: account) }
  let(:root) { "/api/v1/accounts/#{account.id}/agents" }
  let(:reports) { "/api/v2/accounts/#{account.id}/reports" }
  let(:secret) { SecureRandom.hex(24) }
  let(:second_secret) { SecureRandom.hex(24) }
  let(:bridge) { { 'api_access_token' => other.access_token.token, 'X-Zadarma-Token' => secret } }
  let(:second) { bridge.merge('X-Zadarma-PBX' => 'office', 'X-Zadarma-Token' => second_secret) }

  around do |example|
    with_modified_env("ZADARMA_REPORT_TOKEN_#{account.id}" => secret, "ZADARMA_REPORT_TOKEN_#{account.id}__OFFICE" => second_secret) do
      example.run
    end
  end

  def update_number(user, number, **more)
    patch "#{root}/#{user.id}", params: more.merge(zadarma_extension: number), headers: admin.create_new_auth_token, as: :json
  end

  def lookup(headers = bridge, **options)
    get "#{reports}/zadarma_mappings", params: options, headers: headers
    expect(response).to have_http_status(:ok)
    response.parsed_body['mappings']
  end

  def call(key, at, headers = bridge, **options)
    payload = { pbx_call_id: key * 64, started_at: at.to_i, revision: 1, extension: '010', agent_id: nil,
                direction: 'incoming', disposition: 'answered', voicemail: false }
    post "#{reports}/zadarma_calls", params: payload.merge(options), headers: headers, as: :json
    expect(response).to have_http_status(:no_content)
  end

  def report(from)
    get "#{reports}/participation", params: { since: from.to_i, until: (from + 1.hour).to_i, group_by: 'agent' },
                                    headers: admin.create_new_auth_token
    expect(response).to have_http_status(:ok)
    response.parsed_body
  end

  it 'edits and clears the optional field, keeping leading zeros and omitting numbers for normal agents' do
    update_number(agent, ' 010 ', previous_zadarma_extension: nil)
    expect(response.parsed_body).to include('zadarma_extension' => '010', 'zadarma_extensions' => { 'default' => ['010'], 'office' => [] })
    patch "#{root}/#{agent.id}", params: { name: 'Test' }, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['zadarma_extension']).to eq('010')
    get root, headers: admin.create_new_auth_token
    expect(response.parsed_body).to include(include('id' => agent.id, 'zadarma_extension' => '010'))
    get root, headers: agent.create_new_auth_token
    expect(response.parsed_body.first.keys.grep(/zadarma/)).to be_empty
    patch "#{root}/#{agent.id}", params: { zadarma_extension: '777' }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(lookup).to eq('010' => agent.id)
    update_number(agent, '', previous_zadarma_extension: '010')
    expect(lookup).to eq({})
  end

  it 'rejects duplicates, stale edits and bad input without partially updating a profile' do
    update_number(agent, '010')
    update_number(other, '020')
    old_name = other.name
    update_number(other, '010', name: 'Changed')
    expect(response).to have_http_status(:conflict)
    expect(other.reload.name).to eq(old_name)
    update_number(other, nil, previous_zadarma_extension: '777')
    expect(response).to have_http_status(:conflict)
    update_number(other, '010x')
    expect(response).to have_http_status(:unprocessable_entity)
    update_number(other, ['123'])
    expect(response).to have_http_status(:conflict)
    expect(lookup).to eq('010' => agent.id, '020' => other.id)
    update_number(create(:user), '010')
    expect(response).to have_http_status(:not_found)
  end

  it 'isolates accounts and PBXs and requires both credentials for a bridge lookup' do
    update_number(agent, '010')
    update_number(other, '010', zadarma_pbx_id: 'office')
    expect(lookup).to eq('010' => agent.id)
    expect(lookup(second, extension: '010')).to eq('010' => other.id)
    expect(lookup(second, extension: '101')).to be_empty
    foreign = create(:account)
    foreign_member = create(:user, account: foreign).account_users.first
    foreign.zadarma_extensions.create!(account_user: foreign_member, extension: '010')
    [bridge.except('X-Zadarma-Token'), bridge.merge('X-Zadarma-PBX' => 'office'),
     admin.create_new_auth_token.merge('X-Zadarma-Token' => secret)].each do |headers|
      get "#{reports}/zadarma_mappings", headers: headers
      expect(response).to have_http_status(:forbidden)
    end
    get "#{reports}/zadarma_mappings", params: { at: 'yesterday' }, headers: bridge
    expect(response).to have_http_status(:unprocessable_entity)
    call('a', Time.current, bridge)
    call('a', Time.current, second)
    expect(account.zadarma_calls.count).to eq(2)
  end

  it 'uses half-open ownership periods for late imports, gaps and the exact transfer time' do
    start = 1.day.ago.beginning_of_hour
    travel_to(start) { update_number(agent, '010') }
    travel_to(start + 10.minutes) { update_number(agent, '015', previous_zadarma_extension: '010') }
    travel_to(start + 20.minutes) { update_number(other, '010') }
    expect(lookup(bridge, at: start.to_i)).to eq('010' => agent.id)
    expect(lookup(bridge, at: (start + 10.minutes).to_i)).to eq('015' => agent.id)
    expect(lookup(bridge, at: (start + 20.minutes).to_i, extension: '010')).to eq('010' => other.id)
    [start, start + 10.minutes, start + 20.minutes].each_with_index { |at, i| call(i.to_s, at) }
    call('a', start + 30.minutes, bridge, agent_id: agent.id)
    call('a', start + 30.minutes, bridge, revision: 2)
    expect(report(start)).to include(include('id' => agent.id, 'zadarma_answered' => 2),
                                     include('id' => other.id, 'zadarma_answered' => 1),
                                     include('unmapped' => true, 'extension' => '010', 'zadarma_answered' => 1))
  end

  it 'closes active extensions when a membership ends and never reassigns its history' do
    start = 1.day.ago.beginning_of_hour
    travel_to(start) { update_number(agent, '010') }
    agent.account_users.find_by!(account: account).destroy!
    expect(lookup).to be_empty
    update_number(other, '010')
    call('b', start + 1.minute)
    expect(report(start)).to include(include('unmapped' => true, 'zadarma_answered' => 1))
  end
end
