json.extract! list, :id, :project_id, :name, :content_type, :created_at, :updated_at
json.url(list.note? ? project_note_list_url(list.project_id, list) : project_task_list_url(list.project_id, list))
