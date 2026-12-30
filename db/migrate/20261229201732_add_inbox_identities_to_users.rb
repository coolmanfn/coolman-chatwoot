class AddInboxIdentitiesToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :inbox_identities, :jsonb, default: {}, null: false
  end
end
