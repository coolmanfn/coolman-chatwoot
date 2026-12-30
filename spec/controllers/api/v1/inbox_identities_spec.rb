require 'rails_helper'

RSpec.describe 'Agent inbox identities', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, message_signature: 'Default', display_name: 'Alice') }
  let(:inbox) { create(:inbox, account: account) }
  let(:identity) { { account_id: account.id, inbox_id: inbox.id, signature: 'Regards', friendly_name: 'Support' } }

  before { create(:inbox_member, user: agent, inbox: inbox) }

  it 'saves and clears overrides without changing other inboxes or the profile defaults' do
    second = create(:inbox, account: account)
    create(:inbox_member, user: agent, inbox: second)
    put '/api/v1/profile', params: { profile: { inbox_identity: identity } }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['inbox_identities'][inbox.id.to_s]).to eq('signature' => 'Regards', 'friendly_name' => 'Support')

    put '/api/v1/profile', params: { profile: { inbox_identity: identity.merge(inbox_id: second.id, signature: 'Sales') } },
                           headers: agent.create_new_auth_token, as: :json
    put '/api/v1/profile', params: { profile: { inbox_identity: identity.merge(signature: '', friendly_name: '') } },
                           headers: agent.create_new_auth_token, as: :json
    expect(agent.reload.inbox_identities).to eq(second.id.to_s => { 'signature' => 'Sales', 'friendly_name' => 'Support' })
    expect(agent.message_signature).to eq('Default')
    expect(agent.available_name).to eq('Alice')
  end

  it 'rejects an inaccessible inbox, a forged account and header injection' do
    [identity.merge(inbox_id: create(:inbox, account: account).id), identity.merge(account_id: create(:account).id)].each do |invalid|
      put '/api/v1/profile', params: { profile: { inbox_identity: invalid } }, headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:not_found)
    end
    put '/api/v1/profile', params: { profile: { inbox_identity: identity.merge(friendly_name: "Bad\r\nCc: other@example.com") } },
                           headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(agent.reload.inbox_identities).to eq({})
  end

  it 'uses the inbox name for widget history and real-time messages without changing dashboard events' do
    agent.update!(inbox_identities: { inbox.id.to_s => { 'friendly_name' => 'Support' } })
    message = create(:message, account: account, inbox: inbox, sender: agent, message_type: :outgoing)
    data = message.push_event_data

    expect(message.widget_sender_data).to include(name: 'Support', available_name: 'Support')
    expect(message.widget_push_event_data(data)[:sender]).to include(name: 'Support', available_name: 'Support')
    expect(data[:sender][:available_name]).to eq('Alice')
  end
end
