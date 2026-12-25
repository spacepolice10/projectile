module Projects::TaskWorkspace
  extend ActiveSupport::Concern

  private
    def set_task_counts
      @open_counts_by_list = @project.records.open_tasks.group(:list_id).count
      @inbox_count = @open_counts_by_list.fetch(nil, 0)
      @all_count = @open_counts_by_list.values.sum
      @completed_count = @project.records.completed_tasks.count
    end

    def set_task_sidebar
      @lists = @project.lists.order(:id)
      set_task_counts
    end

    def render_task_list_view(scope:, active_list:, heading:, next_path:, list: nil, show_composer: true, empty_message: "No tasks yet.")
      @active_list = active_list
      @heading = heading
      @list = list
      @show_composer = show_composer
      @next_path = next_path
      @empty_message = empty_message
      @collection_id = list ? helpers.dom_id(list, :tasks) : helpers.dom_id(@project, :"#{active_list}_tasks")
      @empty_id = "#{@collection_id}-empty"

      set_record_page scope
      associations = request.format.json? ? { assignee: :avatar_attachment } : [ :rich_text_note, { assignee: :avatar_attachment } ]
      ActiveRecord::Associations::Preloader.new(records: @page.records.map(&:recordable), associations: associations).call
      set_task_sidebar unless request.format.json? || (request.format.turbo_stream? && params[:page].present?)

      respond_to do |format|
        format.turbo_stream { render "projects/tasks/page" } if params[:page].present?
        format.html { render "projects/tasks/list" }
        format.json { render "projects/tasks/index" }
      end
    end
end
