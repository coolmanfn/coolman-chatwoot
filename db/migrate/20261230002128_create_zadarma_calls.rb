class CreateZadarmaCalls < ActiveRecord::Migration[8.0]
  def change
    create_calls
    create_extensions
  end

  private

  def create_calls
    create_table :zadarma_calls do |t|
      t.bigint :account_id, null: false
      t.string :pbx_call_id, null: false
      t.bigint :revision, null: false
      t.datetime :started_at, null: false
      t.string :direction, null: false
      t.string :disposition, null: false
      t.string :extension, null: false, default: ''
      t.bigint :inbox_id
      t.bigint :agent_id
      t.boolean :voicemail, null: false, default: false
      t.string :callback_of
      t.timestamps
      t.index [:account_id, :pbx_call_id], unique: true
      t.index [:account_id, :started_at]
    end
  end

  def create_extensions
    create_table :zadarma_extensions do |t|
      t.bigint :account_id, null: false
      t.bigint :account_user_id, null: false, index: true
      t.string :extension, null: false
      t.timestamps
      t.index [:account_id, :extension], unique: true
    end
  end
end
