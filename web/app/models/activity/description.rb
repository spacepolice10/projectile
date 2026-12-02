class Activity::Description
  attr_reader :activity

  def initialize(activity)
    @activity = activity
  end

  def to_plain_text
    "#{activity.creator_name} #{action_phrase}: #{activity.activityable_name}"
  end

  def to_html(view)
    view.safe_join([
      view.tag.strong(activity.creator_name),
      " #{action_phrase}: ",
      activityable_tag(view)
    ])
  end

  private
    def action_phrase
      case activity.action
      when "task_created"   then "created a task"
      when "task_updated"   then "updated a task"
      when "task_completed" then "completed a task"
      when "task_reopened"  then "reopened a task"
      when "task_deleted"   then "deleted a task"
      when "note_created"   then "created a note"
      when "note_updated"   then "updated a note"
      when "note_deleted"   then "deleted a note"
      end
    end

    def activityable_tag(view)
      if activity.activityable_type == "Record" && activity.activityable_id.present?
        path = if activity.action.start_with?("task_")
          view.project_task_path(activity.project_id, activity.activityable_id)
        else
          view.project_note_path(activity.project_id, activity.activityable_id)
        end

        view.link_to(activity.activityable_name, path)
      else
        activity.activityable_name
      end
    end
end
