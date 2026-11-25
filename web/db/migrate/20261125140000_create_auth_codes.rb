class CreateAuthCodes < ActiveRecord::Migration[8.1]
  def change
    create_table :auth_codes do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :challenge, null: false, index: { unique: true }
      t.string :code_digest, null: false
      t.datetime :expires_at, null: false
      t.integer :attempts, null: false, default: 0
      t.timestamps
    end
  end
end
