# == Schema Information
#
# Table name: custom_filters
#
#  id          :bigint           not null, primary key
#  filter_type :integer          default("conversation"), not null
#  name        :string           not null
#  query       :jsonb            not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint           not null
#  user_id     :bigint           not null
#
# Indexes
#
#  index_custom_filters_on_account_id  (account_id)
#  index_custom_filters_on_user_id     (user_id)
#
class CustomFilter < ApplicationRecord
  belongs_to :user
  belongs_to :account
  has_many :custom_filter_shares, dependent: :delete_all
  has_many :shared_account_users, through: :custom_filter_shares, source: :account_user

  enum :filter_type, { conversation: 0, contact: 1, report: 2 }
  validate :validate_number_of_filters, on: :create
  validate :validate_sharing

  after_create_commit :invalidate_filtered_unread_count_create
  after_update_commit :invalidate_filtered_unread_count_update
  after_destroy_commit :invalidate_filtered_unread_count_destroy

  def self.visible_to(membership)
    filters = where(account_id: membership.account_id)
    own = filters.where(user_id: membership.user_id)
    shared = filters.conversation.where(shared_with_all: true).or(
      filters.conversation.where(id: membership.custom_filter_shares.select(:custom_filter_id))
    )
    own.or(shared.where(user_id: membership.account.account_users.select(:user_id)))
  end

  def validate_number_of_filters
    return true if account.custom_filters.where(user_id: user_id).size < Limits::MAX_CUSTOM_FILTERS_PER_USER

    errors.add :account_id, I18n.t('errors.custom_filters.number_of_records')
  end

  private

  def validate_sharing
    return if !shared_with_all? && shared_account_users.empty?

    errors.add(:filter_type, :invalid) unless conversation?
    errors.add(:shared_with_all, :invalid) if shared_with_all? && shared_account_users.any?
  end

  def invalidate_filtered_unread_count_create
    filtered_count_invalidator.custom_filter_created!(self)
  end

  def invalidate_filtered_unread_count_update
    filtered_count_invalidator.custom_filter_updated!(self)
  end

  def invalidate_filtered_unread_count_destroy
    filtered_count_invalidator.custom_filter_destroyed!(self)
  end

  def filtered_count_invalidator
    ::Conversations::UnreadCounts::FilteredCountInvalidator.new(account)
  end
end
