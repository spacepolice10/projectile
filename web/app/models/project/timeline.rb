class Project::Timeline
  PAGE_SIZE = 50
  TYPES = { "activity" => 0, "post" => 1 }.freeze

  attr_reader :entries, :message_counts, :next_cursor

  def initialize(project, before: nil)
    @cursor = parse_cursor(before)

    posts = project.records.posts.includes(:favorites, user: :avatar_attachment, recordable: :rich_text_body)
    activities = project.activities

    candidates = page_of(posts, "post") + page_of(activities, "activity")
    candidates.sort_by! { |entry| [ entry.created_at, TYPES.fetch(entry_type(entry)), entry.id ] }
    candidates.reverse!

    @entries = candidates.first(PAGE_SIZE)
    @next_cursor = cursor_for(@entries.last) if candidates.size > PAGE_SIZE

    post_ids = @entries.grep(Record).map(&:id)
    @message_counts = Message.where(discussable_type: "Record", discussable_id: post_ids).group(:discussable_id).count
  end

  def older_page?
    @cursor.present?
  end

  private
    def page_of(scope, type)
      if @cursor
        time, cursor_type, id = @cursor

        scope = if type == cursor_type
          scope.where("created_at < :time OR (created_at = :time AND id < :id)", time: time, id: id)
        elsif TYPES.fetch(type) < TYPES.fetch(cursor_type)
          scope.where(created_at: ..time)
        else
          scope.where(created_at: ...time)
        end
      end

      scope.order(created_at: :desc, id: :desc).limit(PAGE_SIZE + 1).to_a
    end

    def entry_type(entry)
      entry.is_a?(Record) ? "post" : "activity"
    end

    def cursor_for(entry)
      [ entry.created_at.iso8601(6), entry_type(entry), entry.id ].join("|")
    end

    def parse_cursor(value)
      return unless value.is_a?(String)

      time, type, id = value.split("|", -1)
      return unless TYPES.key?(type) && id&.match?(/\A[1-9]\d*\z/)

      [ Time.iso8601(time), type, Integer(id, 10) ]
    rescue ArgumentError
      nil
    end
end
