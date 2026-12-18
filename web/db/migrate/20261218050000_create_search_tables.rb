class CreateSearchTables < ActiveRecord::Migration[8.1]
  FTS5_TABLE = "search_records_fts5"
  CONTENT_TABLE = "search_records"

  def up
    create_table CONTENT_TABLE do |t|
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.string :searchable_type, null: false
      t.integer :searchable_id, null: false
      t.string :search_name
      t.text :search_body
      t.timestamps
    end

    add_index CONTENT_TABLE, %i[ searchable_type searchable_id ],
      unique: true, name: "index_search_records_on_searchable"
    add_index CONTENT_TABLE, %i[ project_id searchable_type searchable_id ],
      name: "index_search_records_on_project_and_searchable"

    create_table :search_selections do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :searchable_type, null: false
      t.integer :searchable_id, null: false
      t.datetime :selected_at, null: false
      t.timestamps
    end

    add_index :search_selections, %i[ searchable_type searchable_id ],
      name: "index_search_selections_on_searchable"
    add_index :search_selections, %i[ user_id searchable_type searchable_id ],
      unique: true, name: "index_search_selections_on_user_and_searchable"
    add_index :search_selections, %i[ user_id selected_at ],
      name: "index_search_selections_on_user_id_and_selected_at"

    create_virtual_table FTS5_TABLE, :fts5, [
      "search_name",
      "search_body",
      "content='#{CONTENT_TABLE}'",
      "content_rowid='id'",
      "tokenize='unicode61 remove_diacritics 2'",
      "prefix='2 3 4 5'"
    ]

    create_virtual_table :search_vocabulary, :fts5vocab, %w[ search_records_fts5 row ]

    execute <<~SQL
      CREATE TRIGGER IF NOT EXISTS search_records_ai AFTER INSERT ON #{CONTENT_TABLE} BEGIN
        INSERT INTO #{FTS5_TABLE}(rowid, search_name, search_body)
        VALUES (new.id, new.search_name, new.search_body);
      END;
    SQL

    execute <<~SQL
      CREATE TRIGGER IF NOT EXISTS search_records_ad AFTER DELETE ON #{CONTENT_TABLE} BEGIN
        INSERT INTO #{FTS5_TABLE}(#{FTS5_TABLE}, rowid, search_name, search_body)
        VALUES ('delete', old.id, old.search_name, old.search_body);
      END;
    SQL

    execute <<~SQL
      CREATE TRIGGER IF NOT EXISTS search_records_au AFTER UPDATE ON #{CONTENT_TABLE} BEGIN
        INSERT INTO #{FTS5_TABLE}(#{FTS5_TABLE}, rowid, search_name, search_body)
        VALUES ('delete', old.id, old.search_name, old.search_body);
        INSERT INTO #{FTS5_TABLE}(rowid, search_name, search_body)
        VALUES (new.id, new.search_name, new.search_body);
      END;
    SQL
  end

  def down
    execute "DROP TRIGGER IF EXISTS search_records_ai"
    execute "DROP TRIGGER IF EXISTS search_records_ad"
    execute "DROP TRIGGER IF EXISTS search_records_au"
    execute "DROP TABLE IF EXISTS search_vocabulary"
    execute "DROP TABLE IF EXISTS #{FTS5_TABLE}"
    drop_table :search_selections
    drop_table CONTENT_TABLE
  end
end
