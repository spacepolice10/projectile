class CreateMentions < ActiveRecord::Migration[8.1]
  def change
    create_table :mentions do |t|
      t.references :project, null: false, foreign_key: true
      t.references :mentionable, polymorphic: true, null: false
      t.references :mentioner, null: false, foreign_key: { to_table: :users }
      t.references :mentionee, null: false, foreign_key: { to_table: :users }

      t.timestamps
    end

    add_index :mentions, %i[ mentionable_type mentionable_id mentionee_id ],
      unique: true, name: "index_mentions_on_mentionable_and_mentionee"
    add_index :mentions, %i[ mentionee_id created_at id ],
      name: "index_mentions_on_mentionee_and_created_at"
  end
end
