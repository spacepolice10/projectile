class ReplaceDefaultProjectsWithSti < ActiveRecord::Migration[8.1]
  def up
    add_column :projects, :type, :string
    execute "UPDATE projects SET type = 'PersonalProject' WHERE \"default\" = 1"
    remove_index :projects, name: "index_projects_on_default_owner"
    remove_column :projects, :default, :boolean
    add_index :projects, :user_id, unique: true, where: "type = 'PersonalProject'", name: "index_projects_on_personal_owner"
  end

  def down
    add_column :projects, :default, :boolean, default: false, null: false
    execute "UPDATE projects SET \"default\" = 1 WHERE type = 'PersonalProject'"
    remove_index :projects, name: "index_projects_on_personal_owner"
    remove_column :projects, :type, :string
    add_index :projects, :user_id, unique: true, where: "\"default\" = 1", name: "index_projects_on_default_owner"
  end
end
