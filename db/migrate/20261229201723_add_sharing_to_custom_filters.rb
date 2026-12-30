class AddSharingToCustomFilters < ActiveRecord::Migration[8.0]
  def change
    add_column :custom_filters, :shared_with_all, :boolean, default: false, null: false

    create_table :custom_filter_shares do |t|
      t.references :custom_filter, null: false, index: false
      t.references :account_user, null: false
      t.timestamps
      t.index [:custom_filter_id, :account_user_id], unique: true
    end
  end
end
