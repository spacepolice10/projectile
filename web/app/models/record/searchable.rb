module Record::Searchable
  extend ActiveSupport::Concern
  include ::Searchable

  included do
    self.search_preload = [ :project, { user: :avatar_attachment, recordable: :rich_text_body } ]
  end

  def search_name
    case recordable_type
    when "Task"
      task.body.to_plain_text.squish.truncate(255)
    when "Note"
      note.name.truncate(255)
    when "Post"
      post.body.to_plain_text.squish.truncate(255)
    else
      super
    end
  end

  def search_body
    case recordable_type
    when "Task"
      [ task.body.to_plain_text, task.note.to_plain_text, *task.subtasks.pluck(:name) ].compact_blank.join(" ")
    when "Note"
      note.body.to_plain_text
    when "Post"
      post.body.to_plain_text
    else
      super
    end
  end

  def search_result_name
    case recordable_type
    when "Task"
      task.body.to_plain_text.squish.presence || "Untitled task"
    when "Note"
      note.name
    when "Post"
      post.body.to_plain_text.squish.presence || "Untitled post"
    end
  end

  def search_result_excerpt
    note.excerpt if note?
  end

  def search_result_icon
    case recordable_type
    when "Task"
      task.completed? ? "circle-check" : "square"
    when "Note"
      "note"
    when "Post"
      "message"
    end
  end

  def search_result_type
    recordable_type
  end
end
