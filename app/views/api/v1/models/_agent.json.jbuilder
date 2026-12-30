json.id resource.id
# could be nil for a deleted agent hence the safe operator before account id
json.account_id Current.account&.id
json.availability_status resource.availability_status
json.auto_offline resource.auto_offline
json.confirmed resource.confirmed?
json.email resource.email
json.provider resource.provider
json.available_name resource.available_name
json.custom_attributes resource.custom_attributes if resource.custom_attributes.present?
json.name resource.name
json.role resource.role
json.thumbnail resource.avatar_url
json.custom_role_id resource.current_account_user&.custom_role_id if ChatwootApp.enterprise?
if @zadarma_by_member
  lines = @zadarma_by_member.fetch(resource.current_account_user.id, []).group_by(&:second)
  numbers = (@zadarma_pbxs | lines.keys).index_with { |pbx| lines.fetch(pbx, []).map(&:last) }
  json.zadarma_extension numbers[ZadarmaExtension::DEFAULT_PBX].first
  json.zadarma_extensions numbers
end
