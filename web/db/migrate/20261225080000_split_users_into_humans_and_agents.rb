class SplitUsersIntoHumansAndAgents < ActiveRecord::Migration[8.1]
  def up
    create_table :humans do |t|
      t.string :email_address, null: false
      t.datetime :onboarding_finished_at
      t.string :wallpaper
      t.timestamps
    end
    add_index :humans, :email_address, unique: true

    create_table :agents do |t|
      t.string :provider
      t.text :system_prompt
      t.references :spawned_by, foreign_key: { to_table: :users }
      t.json :scopes, null: false, default: []
      t.timestamps
    end

    add_column :users, :identity_type, :string
    add_column :users, :identity_id, :integer

    users = select_all("SELECT id, email_address, onboarding_finished_at, wallpaper, created_at, updated_at FROM users")
    users.each do |row|
      email = connection.quote(row["email_address"])
      onboarding = connection.quote(row["onboarding_finished_at"])
      wallpaper = connection.quote(row["wallpaper"])
      created_at = connection.quote(row["created_at"])
      updated_at = connection.quote(row["updated_at"])

      human_id = insert(<<~SQL.squish)
        INSERT INTO humans (email_address, onboarding_finished_at, wallpaper, created_at, updated_at)
        VALUES (#{email}, #{onboarding}, #{wallpaper}, #{created_at}, #{updated_at})
      SQL

      execute(<<~SQL.squish)
        UPDATE users
        SET identity_type = 'Human', identity_id = #{connection.quote(human_id)}
        WHERE id = #{connection.quote(row["id"])}
      SQL
    end

    change_column_null :users, :identity_type, false
    change_column_null :users, :identity_id, false
    add_index :users, %i[ identity_type identity_id ], unique: true

    remove_index :users, :email_address
    remove_column :users, :email_address
    remove_column :users, :onboarding_finished_at
    remove_column :users, :wallpaper
  end

  def down
    add_column :users, :email_address, :string
    add_column :users, :onboarding_finished_at, :datetime
    add_column :users, :wallpaper, :string

    humans = select_all(<<~SQL.squish)
      SELECT users.id AS user_id, humans.email_address, humans.onboarding_finished_at, humans.wallpaper
      FROM users
      INNER JOIN humans ON users.identity_type = 'Human' AND users.identity_id = humans.id
    SQL

    humans.each do |row|
      execute(<<~SQL.squish)
        UPDATE users
        SET email_address = #{connection.quote(row["email_address"])},
            onboarding_finished_at = #{connection.quote(row["onboarding_finished_at"])},
            wallpaper = #{connection.quote(row["wallpaper"])}
        WHERE id = #{connection.quote(row["user_id"])}
      SQL
    end

    change_column_null :users, :email_address, false
    add_index :users, :email_address, unique: true

    remove_index :users, %i[ identity_type identity_id ]
    remove_column :users, :identity_type
    remove_column :users, :identity_id

    drop_table :agents
    drop_table :humans
  end
end
