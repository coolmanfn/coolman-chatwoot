require 'rails_helper'

RSpec.describe 'Shared conversation folders', type: :request do
  let(:account) { create(:account) }
  let(:owner) { create(:user, account: account) }
  let(:recipient) { create(:user, account: account) }
  let(:other) { create(:user, account: account) }
  let(:query) { { payload: [{ attribute_key: 'status', filter_operator: 'equal_to', values: ['open'] }] } }
  let(:path) { "/api/v1/accounts/#{account.id}/custom_filters" }
  let(:folder) { create(:custom_filter, account: account, user: owner, query: query, shared_with_all: true) }

  it 'accepts the dashboard payload, shares only the selected folder and hides the recipient list' do
    create(:custom_filter, account: account, user: owner)
    post path, headers: owner.create_new_auth_token,
               params: { name: 'Open', filter_type: 0, query: query, shared_with_all: false, shared_agent_ids: [recipient.id] }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('shared_agent_ids' => [recipient.id], 'is_owner' => true)
    id = response.parsed_body['id']

    get path, headers: recipient.create_new_auth_token
    expect(response.parsed_body).to contain_exactly(include('id' => id, 'is_owner' => false))
    expect(response.parsed_body.first).not_to have_key('shared_agent_ids')
    get "#{path}/#{id}", headers: other.create_new_auth_token
    expect(response).to have_http_status(:not_found)
  end

  it 'clears selective shares when sharing with everyone and supports revocation' do
    folder.update!(shared_with_all: false, shared_account_users: [recipient.account_users.find_by!(account: account)])
    id = folder.id
    patch "#{path}/#{id}", params: { shared_with_all: true }, headers: owner.create_new_auth_token, as: :json
    expect(response.parsed_body['shared_agent_ids']).to eq([])
    get "#{path}/#{id}", headers: other.create_new_auth_token
    expect(response).to have_http_status(:ok)
    patch "#{path}/#{id}", params: { shared_with_all: false }, headers: owner.create_new_auth_token, as: :json
    get "#{path}/#{id}", headers: recipient.create_new_auth_token
    expect(response).to have_http_status(:not_found)
  end

  it 'prevents recipients from editing, resharing or deleting' do
    patch "#{path}/#{folder.id}", params: { name: 'Edited', shared_with_all: false }, headers: recipient.create_new_auth_token, as: :json
    expect(response).to have_http_status(:not_found)
    delete "#{path}/#{folder.id}", headers: recipient.create_new_auth_token
    expect(response).to have_http_status(:not_found)
    expect(folder.reload).to be_shared_with_all
  end

  it 'rejects unrelated accounts, malformed settings and sharing non-conversation filters' do
    [{ shared_agent_ids: [create(:user).id] }, { shared_agent_ids: ['bad'] }, { shared_with_all: 'yes' },
     { filter_type: 'contact', shared_with_all: true }].each do |invalid|
      patch "#{path}/#{folder.id}", headers: owner.create_new_auth_token, params: invalid, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  it 'lets a recipient filter and self-assign within their inbox permissions' do
    visible = create(:conversation, account: account, status: :open)
    hidden = create(:conversation, account: account, status: :open)
    create(:inbox_member, inbox: visible.inbox, user: recipient)
    get "#{path}/#{folder.id}", headers: recipient.create_new_auth_token
    post "/api/v1/accounts/#{account.id}/conversations/filter", params: response.parsed_body.fetch('query'),
                                                                headers: recipient.create_new_auth_token, as: :json
    expect(response.parsed_body.fetch('payload').pluck('id')).to eq([visible.display_id])

    [visible, hidden].each do |conversation|
      post "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/assignments",
           params: { assignee_id: recipient.id }, headers: recipient.create_new_auth_token, as: :json
    end
    expect(visible.reload.assignee).to eq(recipient)
    expect(hidden.reload.assignee).to be_nil
  end
end
