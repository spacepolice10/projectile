class AllowLooseTasks < ActiveRecord::Migration[8.1]
  def up
    change_column_null :tasks, :list_id, true
    execute 'UPDATE tasks SET list_id = NULL WHERE list_id IN (SELECT id FROM lists WHERE "default" = 1)'
    execute 'DELETE FROM lists WHERE "default" = 1'
    remove_index :lists, name: "index_lists_on_default_project"
    remove_column :lists, :default, :boolean
    add_column :lists, :content_type, :string, default: "task", null: false
    add_check_constraint :lists, "content_type IN ('task', 'note')", name: "lists_content_type_check"
    add_reference :notes, :list, foreign_key: true
  end

  def down
    if select_value("SELECT COUNT(*) FROM lists WHERE content_type = 'note'").to_i.positive?
      raise ActiveRecord::IrreversibleMigration, "Note lists cannot be represented by the previous schema"
    end

    remove_reference :notes, :list, foreign_key: true
    remove_check_constraint :lists, name: "lists_content_type_check"
    remove_column :lists, :content_type, :string
    add_column :lists, :default, :boolean, null: false, default: false
    add_index :lists, :project_id, unique: true, where: '"default" = 1', name: "index_lists_on_default_project"

    execute <<~SQL
      INSERT INTO lists (project_id, name, "default", created_at, updated_at)
      SELECT id, 'Default list', 1, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM projects
    SQL
    execute <<~SQL
      UPDATE tasks SET list_id = (
        SELECT lists.id FROM records
        JOIN lists ON lists.project_id = records.project_id AND lists."default" = 1
        WHERE records.recordable_type = 'Task' AND records.recordable_id = tasks.id
      ) WHERE list_id IS NULL
    SQL
    change_column_null :tasks, :list_id, false
  end
end
