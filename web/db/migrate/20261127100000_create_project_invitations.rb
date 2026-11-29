class CreateProjectInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :project_invitations do |t|
      t.references :project, null: false, foreign_key: true
      t.references :inviter, null: false, foreign_key: { to_table: :users }
      t.string :email_address, null: false
      t.integer :role, null: false, default: 1
      t.string :token, null: false
      t.datetime :accepted_at
      t.timestamps
      t.index :token, unique: true
      t.index [ :project_id, :email_address ], unique: true, where: "accepted_at IS NULL", name: "index_project_invitations_on_pending_email"
      t.check_constraint "role IN (0, 1, 2)", name: "project_invitations_role_check"
    end
  end
end
