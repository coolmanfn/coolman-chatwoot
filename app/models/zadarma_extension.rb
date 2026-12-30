class ZadarmaExtension < ApplicationRecord
  DEFAULT_PBX = 'default'.freeze
  PBX_FORMAT = /\A[a-z0-9_]{1,32}\z/
  NUMBER_FORMAT = /\A[0-9]{1,6}\z/

  belongs_to :account
  belongs_to :account_user

  scope :active, -> { where(ends_at: nil) }
  scope :at, lambda { |time|
    where(starts_at: ..time).or(where(starts_at: nil))
                            .merge(where(ends_at: nil).or(where(arel_table[:ends_at].gt(time))))
  }

  validates :pbx_id, format: { with: PBX_FORMAT }
  validates :extension, format: { with: NUMBER_FORMAT }
  validates :extension, uniqueness: { scope: [:account_id, :pbx_id], conditions: -> { active } }, if: -> { ends_at.nil? }
  validate :validate_membership

  def self.mappings
    joins(:account_user).pluck(:pbx_id, :extension, AccountUser.arel_table[:user_id]).to_h do |pbx, number, agent|
      [[pbx, number], agent]
    end
  end

  def self.token_key(account_id, pbx)
    key = "ZADARMA_REPORT_TOKEN_#{account_id}"
    pbx == DEFAULT_PBX ? key : "#{key}__#{pbx.upcase}"
  end

  def self.configured_pbxs(account_id)
    prefix = "#{token_key(account_id, DEFAULT_PBX)}__"
    additional = ENV.keys.filter_map { |key| key.delete_prefix(prefix).downcase if key.start_with?(prefix) }
    [DEFAULT_PBX] | additional.grep(PBX_FORMAT).sort
  end

  private

  def validate_membership
    errors.add(:account_user_id, :invalid) unless account_user&.account_id == account_id
  end
end
