class CreateLists < ActiveRecord::Migration[8.1]
  def up
    create_table :lists do |t|
      t.references :project, null: false, foreign_key: true
      t.string :name, null: false
      t.boolean :default, null: false, default: false
      t.timestamps

      t.index :project_id, unique: true, where: '"default" = 1', name: 'index_lists_on_default_project'
    end

    add_reference :tasks, :list, foreign_key: true

    execute <<~SQL
      INSERT INTO lists (project_id, name, "default", created_at, updated_at)
      SELECT id, 'Default list', 1, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM projects
    SQL

    execute <<~SQL
      UPDATE tasks SET list_id = (
        SELECT lists.id FROM records
        JOIN lists ON lists.project_id = records.project_id AND lists."default" = 1
        WHERE records.recordable_type = 'Task' AND records.recordable_id = tasks.id
      )
    SQL

    change_column_null :tasks, :list_id, false
  end

  def down
    remove_reference :tasks, :list, foreign_key: true
    drop_table :lists
  end
end
