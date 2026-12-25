class CreateNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :notifications do |t|
      t.references :user, null: false, foreign_key: true
      t.references :creator, null: false, foreign_key: { to_table: :users }
      t.references :project, null: false, foreign_key: true
      t.references :source, polymorphic: true, null: false
      t.datetime :read_at
      t.integer :unread_count, null: false, default: 1

      t.timestamps
    end

    add_index :notifications, %i[ user_id source_type source_id ], unique: true, name: "index_notifications_on_user_and_source"
    add_index :notifications, %i[ user_id read_at created_at id ], name: "index_notifications_on_user_read_order"

    reversible do |dir|
      dir.up do
        execute <<~SQL
          INSERT INTO notifications (user_id, creator_id, project_id, source_type, source_id, unread_count, created_at, updated_at)
          SELECT mentionee_id, mentioner_id, project_id, 'Mention', id, 1, created_at, updated_at
          FROM mentions
        SQL
      end
    end
  end
end
