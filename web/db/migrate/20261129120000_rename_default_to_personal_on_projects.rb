class RenameDefaultToPersonalOnProjects < ActiveRecord::Migration[8.1]
  def up
    remove_index :projects, name: "index_projects_on_default_owner"
    rename_column :projects, :default, :personal
    add_index :projects, :user_id, unique: true, where: "personal = 1", name: "index_projects_on_personal_owner"
  end

  def down
    remove_index :projects, name: "index_projects_on_personal_owner"
    rename_column :projects, :personal, :default
    add_index :projects, :user_id, unique: true, where: "\"default\" = 1", name: "index_projects_on_default_owner"
  end
end
