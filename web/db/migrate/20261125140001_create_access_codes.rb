class CreateAccessCodes < ActiveRecord::Migration[8.1]
  def change
    create_table :access_codes do |t|
      t.references :user, null: false, foreign_key: true
      t.string :code_digest, null: false, index: { unique: true }
      t.string :code_prefix, null: false
      t.string :description
      t.timestamps
    end
  end
end
