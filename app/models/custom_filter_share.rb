class CustomFilterShare < ApplicationRecord
  belongs_to :custom_filter
  belongs_to :account_user

  validate :same_account

  private

  def same_account
    return if account_user&.account_id == custom_filter&.account_id

    errors.add(:account_user, :invalid)
  end
end
