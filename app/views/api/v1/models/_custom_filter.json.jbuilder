json.id resource.id
json.name resource.name
json.filter_type resource.filter_type
json.query resource.query
json.created_at resource.created_at
json.updated_at resource.updated_at
if resource.conversation?
  json.is_owner resource.user_id == Current.user.id
  json.shared_with_all resource.shared_with_all
  json.shared_agent_ids resource.shared_account_users.map(&:user_id) if resource.user_id == Current.user.id
end
