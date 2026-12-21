json.extract! list, :id, :project_id, :name, :created_at, :updated_at
json.task_number local_assigns.fetch(:task_number) { @open_counts_by_list&.fetch(list.id, 0) || @open_count || 0 }
json.url project_task_list_url(list.project_id, list)
