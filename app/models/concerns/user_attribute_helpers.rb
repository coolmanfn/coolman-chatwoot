module UserAttributeHelpers
  extend ActiveSupport::Concern

  included do
    validate :validate_inbox_identities, if: :will_save_change_to_inbox_identities?
  end

  def set_inbox_identity(inbox_id, identity)
    settings = identity.stringify_keys.transform_values(&:strip).compact_blank
    if settings.empty?
      inbox_identities.delete(inbox_id.to_s)
    else
      inbox_identities[inbox_id.to_s] = settings
    end
  end

  def friendly_name_for(inbox_id)
    inbox_identities.dig(inbox_id.to_s, 'friendly_name').presence
  end

  def available_name
    self[:display_name].presence || name
  end

  def availability_status
    current_account_user&.availability_status
  end

  def auto_offline
    current_account_user&.auto_offline
  end

  def inviter
    current_account_user&.inviter
  end

  def active_account_user
    account_users.order(Arel.sql('active_at DESC NULLS LAST'))&.first
  end

  def current_account_user
    # We want to avoid subsequent queries in case where the association is preloaded.
    # using where here will trigger n+1 queries.
    account_users.find { |ac_usr| ac_usr.account_id == Current.account.id } if Current.account
  end

  def account
    current_account_user&.account
  end

  def administrator?
    current_account_user&.administrator?
  end

  def agent?
    current_account_user&.agent?
  end

  def role
    current_account_user&.role
  end

  # Used internally for Chatwoot in Chatwoot
  def hmac_identifier
    hmac_key = GlobalConfig.get('CHATWOOT_INBOX_HMAC_KEY')['CHATWOOT_INBOX_HMAC_KEY']
    return OpenSSL::HMAC.hexdigest('sha256', hmac_key, email) if hmac_key.present?

    ''
  end

  private

  def validate_inbox_identities
    return if inbox_identities.is_a?(Hash) && inbox_identities.values.all? { |settings| valid_inbox_identity?(settings) }

    errors.add(:inbox_identities, :invalid)
  end

  def valid_inbox_identity?(settings)
    return false unless settings.is_a?(Hash) && settings.values.all?(String)

    friendly_name = settings['friendly_name']
    friendly_name.nil? || (friendly_name.length <= 100 && !friendly_name.match?(/[[:cntrl:]<>]/))
  end
end
