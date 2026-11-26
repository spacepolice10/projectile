class CreateProjects < ActiveRecord::Migration[8.1]
  def change
    create_table :projects do |t|
      t.string :name, null: false
      t.references :user, null: false, foreign_key: true
      t.integer :visibility, null: false, default: 0
      t.timestamps
      t.index :visibility
      t.check_constraint "visibility IN (0, 1)", name: "projects_visibility_check"
    end

    create_table :project_memberships do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.references :user, null: false, foreign_key: true
      t.timestamps
      t.integer :role, null: false, default: 1
      t.index [ :project_id, :user_id ], unique: true
      t.index :project_id, unique: true, where: "role = 3", name: "index_project_memberships_on_creator"
      t.check_constraint "role IN (0, 1, 2, 3)", name: "project_memberships_role_check"
    end
  end
end
