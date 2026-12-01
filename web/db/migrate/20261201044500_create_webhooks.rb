class CreateWebhooks < ActiveRecord::Migration[8.1]
  def change
    create_table :webhooks do |t|
      t.references :user, null: false, foreign_key: true
      t.references :project, null: false, foreign_key: true
      t.string :name, null: false
      t.string :code_digest, null: false
      t.string :code_prefix, null: false
      t.boolean :active, default: true, null: false
      t.timestamps
      t.index :code_digest, unique: true
    end
  end
end
