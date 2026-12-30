class ZadarmaCall < ApplicationRecord
  # The bridge sends SHA-256 keys for both ends of the relationship.
  KEY = /\A[0-9a-f]{64}\z/
  MISSED = ['cancel', 'busy', 'no answer', 'noanswer', 'no_answer'].freeze
  belongs_to :account
  belongs_to :inbox, optional: true

  validates :pbx_id, format: { with: ZadarmaExtension::PBX_FORMAT }
  validates :pbx_call_id, format: { with: KEY }
  validates :callback_of, format: { with: KEY }, allow_nil: true
  validates :extension, format: { with: /\A[0-9]{0,6}\z/ }
  validates :direction, inclusion: { in: %w[incoming outgoing] }
  validates :disposition, format: { with: /\A[a-z][a-z ,_-]{0,47}\z/ }
  validates :revision, numericality: { only_integer: true, greater_than: 0 }
  validates :started_at, presence: true
  validate :validate_callback, if: :callback_of?
  validate :validate_ownership

  private

  def validate_ownership
    errors.add(:inbox_id, :invalid) if inbox_id && inbox&.account_id != account_id
    errors.add(:agent_id, :invalid) if agent_id && (extension.blank? || !account.account_users.exists?(user_id: agent_id))
  end

  def validate_callback
    parent = account.zadarma_calls.find_by(pbx_id: pbx_id, pbx_call_id: callback_of)
    valid = direction == 'outgoing' && parent&.direction == 'incoming' && inbox_id && inbox_id == parent.inbox_id
    errors.add(:callback_of, :invalid) unless valid && follows_missed_call?(parent)
  end

  def follows_missed_call?(parent)
    started_at && started_at > parent.started_at && (parent.voicemail || MISSED.include?(parent.disposition))
  end
end
