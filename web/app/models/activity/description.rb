class Activity::Description
  attr_reader :activity

  def initialize(activity)
    @activity = activity
  end

  def to_plain_text
    "#{creator_name} #{action_phrase}: #{subject_name}"
  end

  def to_html(view)
    view.safe_join([
      view.tag.strong(creator_name),
      " #{action_phrase}: ",
      view.tag.span(subject_name)
    ])
  end

  def subject_name
    record = activity.activityable
    if record.note?
      record.note.name
    else
      record.recordable.body.to_plain_text.lines.map(&:strip).find(&:present?)&.truncate(160) ||
        "Untitled #{record.recordable_name}"
    end
  end

  private
    def creator_name
      activity.creator.name.presence || "User ##{activity.creator.id}"
    end

    def action_phrase
      case activity.action
      when "task_created"   then "created a task"
      when "task_updated"   then "updated a task"
      when "task_completed" then "completed a task"
      when "task_reopened"  then "reopened a task"
      when "note_created"   then "created a note"
      when "note_updated"   then "updated a note"
      when "post_created"   then "published a post"
      else activity.action.to_s.tr("_", " ")
      end
    end
end
