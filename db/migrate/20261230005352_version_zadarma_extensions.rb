class VersionZadarmaExtensions < ActiveRecord::Migration[8.0]
  def change
    add_column :zadarma_calls, :pbx_id, :string, default: 'default', null: false
    add_column :zadarma_extensions, :pbx_id, :string, default: 'default', null: false
    add_column :zadarma_extensions, :starts_at, :datetime
    add_column :zadarma_extensions, :ends_at, :datetime

    add_index :zadarma_calls, [:account_id, :pbx_id, :pbx_call_id], unique: true
    remove_index :zadarma_calls, [:account_id, :pbx_call_id], unique: true
    add_index :zadarma_extensions, [:account_id, :pbx_id, :extension], unique: true, where: 'ends_at IS NULL',
                                                                       name: 'unique_active_zadarma_extension'
    add_index :zadarma_extensions, [:account_id, :pbx_id, :extension, :starts_at], name: 'zadarma_extension_history'
    remove_index :zadarma_extensions, [:account_id, :extension], unique: true

    reversible do |dir|
      dir.down { check_legacy_compatibility! }
    end
  end

  private

  def check_legacy_compatibility!
    extensions = Class.new(ActiveRecord::Base) { self.table_name = 'zadarma_extensions' }
    calls = Class.new(ActiveRecord::Base) { self.table_name = 'zadarma_calls' }
    return unless extensions.where.not(starts_at: nil).or(extensions.where.not(ends_at: nil)).exists? ||
                  extensions.where.not(pbx_id: 'default').exists? || calls.where.not(pbx_id: 'default').exists?

    raise ActiveRecord::IrreversibleMigration, 'Preserve PBX ownership history before reverting to single-PBX mappings'
  end
end
