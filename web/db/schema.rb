# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_25_063100) do
  create_table "access_codes", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "code_digest", null: false
    t.string "code_prefix", null: false
    t.string "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code_digest"], name: "index_access_codes_on_code_digest", unique: true
    t.index ["user_id"], name: "index_access_codes_on_user_id"
  end

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "activities", force: :cascade do |t|
    t.integer "project_id", null: false
    t.integer "creator_id", null: false
    t.string "activityable_type", null: false
    t.integer "activityable_id", null: false
    t.string "action", null: false
    t.json "particulars", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["activityable_type", "activityable_id"], name: "index_activities_on_activityable"
    t.index ["creator_id"], name: "index_activities_on_creator_id"
    t.index ["project_id", "created_at", "id"], name: "index_activities_on_project_id_and_created_at_and_id"
    t.index ["project_id"], name: "index_activities_on_project_id"
  end

  create_table "auth_codes", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "challenge", null: false
    t.string "code_digest", null: false
    t.datetime "expires_at", null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["challenge"], name: "index_auth_codes_on_challenge", unique: true
    t.index ["email_address"], name: "index_auth_codes_on_email_address", unique: true
  end

  create_table "favorites", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "favoritable_type", null: false
    t.integer "favoritable_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["favoritable_type", "favoritable_id"], name: "index_favorites_on_favoritable"
    t.index ["user_id", "favoritable_type", "favoritable_id"], name: "index_favorites_on_user_and_favoritable", unique: true
    t.index ["user_id"], name: "index_favorites_on_user_id"
  end

  create_table "lists", force: :cascade do |t|
    t.integer "project_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_lists_on_project_id"
  end

  create_table "mentions", force: :cascade do |t|
    t.integer "project_id", null: false
    t.string "mentionable_type", null: false
    t.integer "mentionable_id", null: false
    t.integer "mentioner_id", null: false
    t.integer "mentionee_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["mentionable_type", "mentionable_id", "mentionee_id"], name: "index_mentions_on_mentionable_and_mentionee", unique: true
    t.index ["mentionable_type", "mentionable_id"], name: "index_mentions_on_mentionable"
    t.index ["mentionee_id", "created_at", "id"], name: "index_mentions_on_mentionee_and_created_at"
    t.index ["mentionee_id"], name: "index_mentions_on_mentionee_id"
    t.index ["mentioner_id"], name: "index_mentions_on_mentioner_id"
    t.index ["project_id"], name: "index_mentions_on_project_id"
  end

  create_table "messages", force: :cascade do |t|
    t.string "discussable_type", null: false
    t.integer "discussable_id", null: false
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["discussable_type", "discussable_id"], name: "index_messages_on_discussable"
    t.index ["user_id"], name: "index_messages_on_user_id"
  end

  create_table "notes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "notifications", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "creator_id", null: false
    t.integer "project_id", null: false
    t.string "source_type", null: false
    t.integer "source_id", null: false
    t.datetime "read_at"
    t.integer "unread_count", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_notifications_on_creator_id"
    t.index ["project_id"], name: "index_notifications_on_project_id"
    t.index ["source_type", "source_id"], name: "index_notifications_on_source"
    t.index ["user_id", "read_at", "created_at", "id"], name: "index_notifications_on_user_read_order"
    t.index ["user_id", "source_type", "source_id"], name: "index_notifications_on_user_and_source", unique: true
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "posts", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "project_invitations", force: :cascade do |t|
    t.integer "project_id", null: false
    t.integer "inviter_id", null: false
    t.string "email_address", null: false
    t.integer "role", default: 1, null: false
    t.string "code", null: false
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_project_invitations_on_code", unique: true
    t.index ["inviter_id"], name: "index_project_invitations_on_inviter_id"
    t.index ["project_id", "email_address"], name: "index_project_invitations_on_pending_email", unique: true, where: "accepted_at IS NULL"
    t.index ["project_id"], name: "index_project_invitations_on_project_id"
    t.check_constraint "role IN (0, 1, 2)", name: "project_invitations_role_check"
  end

  create_table "project_memberships", force: :cascade do |t|
    t.integer "project_id", null: false
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "role", default: 1, null: false
    t.index ["project_id", "user_id"], name: "index_project_memberships_on_project_id_and_user_id", unique: true
    t.index ["project_id"], name: "index_project_memberships_on_creator", unique: true, where: "role = 3"
    t.index ["user_id"], name: "index_project_memberships_on_user_id"
    t.check_constraint "role IN (0, 1, 2, 3)", name: "project_memberships_role_check"
  end

  create_table "projects", force: :cascade do |t|
    t.string "name", null: false
    t.integer "user_id", null: false
    t.integer "visibility", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "personal", default: false, null: false
    t.text "description"
    t.index ["user_id"], name: "index_projects_on_personal_owner", unique: true, where: "personal = 1"
    t.index ["user_id"], name: "index_projects_on_user_id"
    t.index ["visibility"], name: "index_projects_on_visibility"
    t.check_constraint "visibility IN (0, 1)", name: "projects_visibility_check"
  end

  create_table "push_subscriptions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.text "endpoint", null: false
    t.string "p256dh_key", null: false
    t.string "auth_key", null: false
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "endpoint"], name: "index_push_subscriptions_on_user_id_and_endpoint", unique: true
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "records", force: :cascade do |t|
    t.integer "project_id", null: false
    t.integer "user_id", null: false
    t.string "recordable_type", null: false
    t.integer "recordable_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "list_id"
    t.index ["list_id"], name: "index_records_on_list_id"
    t.index ["project_id", "recordable_type", "created_at", "id"], name: "index_records_for_project_pagination"
    t.index ["project_id"], name: "index_records_on_project_id"
    t.index ["recordable_type", "recordable_id"], name: "index_records_on_recordable", unique: true
    t.index ["user_id"], name: "index_records_on_user_id"
  end

  create_table "search_records", force: :cascade do |t|
    t.integer "project_id", null: false
    t.string "searchable_type", null: false
    t.integer "searchable_id", null: false
    t.string "search_name"
    t.text "search_body"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "searchable_type", "searchable_id"], name: "index_search_records_on_project_and_searchable"
    t.index ["project_id"], name: "index_search_records_on_project_id"
    t.index ["searchable_type", "searchable_id"], name: "index_search_records_on_searchable", unique: true
  end

  create_table "search_selections", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "searchable_type", null: false
    t.integer "searchable_id", null: false
    t.datetime "selected_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["searchable_type", "searchable_id"], name: "index_search_selections_on_searchable"
    t.index ["user_id", "searchable_type", "searchable_id"], name: "index_search_selections_on_user_and_searchable", unique: true
    t.index ["user_id", "selected_at"], name: "index_search_selections_on_user_id_and_selected_at"
    t.index ["user_id"], name: "index_search_selections_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "subtasks", force: :cascade do |t|
    t.integer "tasklist_id", null: false
    t.string "name", null: false
    t.boolean "completed", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tasklist_id"], name: "index_subtasks_on_tasklist_id"
  end

  create_table "tasklists", force: :cascade do |t|
    t.integer "task_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["task_id"], name: "index_tasklists_on_task_id", unique: true
  end

  create_table "tasks", force: :cascade do |t|
    t.boolean "completed", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "deadline"
    t.string "repeat_rule"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name"
    t.datetime "onboarding_finished_at"
    t.string "wallpaper"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  create_table "webhooks", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "project_id", null: false
    t.string "name", null: false
    t.string "code_digest", null: false
    t.string "code_prefix", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code_digest"], name: "index_webhooks_on_code_digest", unique: true
    t.index ["project_id"], name: "index_webhooks_on_project_id"
    t.index ["user_id"], name: "index_webhooks_on_user_id"
  end

  add_foreign_key "access_codes", "users"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "activities", "projects"
  add_foreign_key "activities", "users", column: "creator_id"
  add_foreign_key "favorites", "users"
  add_foreign_key "lists", "projects"
  add_foreign_key "mentions", "projects"
  add_foreign_key "mentions", "users", column: "mentionee_id"
  add_foreign_key "mentions", "users", column: "mentioner_id"
  add_foreign_key "messages", "users"
  add_foreign_key "notifications", "projects"
  add_foreign_key "notifications", "users"
  add_foreign_key "notifications", "users", column: "creator_id"
  add_foreign_key "project_invitations", "projects"
  add_foreign_key "project_invitations", "users", column: "inviter_id"
  add_foreign_key "project_memberships", "projects"
  add_foreign_key "project_memberships", "users"
  add_foreign_key "projects", "users"
  add_foreign_key "push_subscriptions", "users"
  add_foreign_key "records", "lists"
  add_foreign_key "records", "projects"
  add_foreign_key "records", "users"
  add_foreign_key "search_records", "projects", on_delete: :cascade
  add_foreign_key "search_selections", "users", on_delete: :cascade
  add_foreign_key "sessions", "users"
  add_foreign_key "subtasks", "tasklists"
  add_foreign_key "tasklists", "tasks"
  add_foreign_key "webhooks", "projects"
  add_foreign_key "webhooks", "users"

  # Virtual tables defined in this database.
  # Note that virtual tables may not work with other database engines. Be careful if changing database.
  create_virtual_table "search_records_fts5", "fts5", ["search_name", "search_body", "content='search_records'", "content_rowid='id'", "tokenize='unicode61 remove_diacritics 2'", "prefix='2 3 4 5'"]
  create_virtual_table "search_vocabulary", "fts5vocab", ["search_records_fts5", "row"]
end
