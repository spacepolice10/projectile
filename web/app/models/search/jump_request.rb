class Search::JumpRequest
  LIMIT = 8

  Item = Data.define(:name, :subtitle, :path, :icon, :section_image, :project, :priority, :searchable_text)

  class << self
    def call(user:, search_term:)
      new(user: user, search_term: search_term).call
    end
  end

  def initialize(user:, search_term:)
    @user = user
    @search_term = normalize_text(search_term)
    @terms = Search::TermBuilder.term_list(@search_term)
  end

  def call
    return [] if @terms.empty?

    candidates
      .filter_map { |item| score(item) }
      .sort_by { |rank, item| [ rank, item.priority, item.name.downcase ] }
      .first(LIMIT)
      .map(&:last)
  end

  private
    def routes
      Rails.application.routes.url_helpers
    end

    def candidates
      global_items + project_items
    end

    def global_items
      [
        build_item("Favorites", nil, routes.favorites_path, "heart", priority: 1),
        build_item("Upcoming", nil, routes.upcoming_path, "calendar", priority: 1),
        build_item("Activity", nil, routes.activities_path, "list", priority: 1),
        build_item("Profile", nil, routes.edit_profile_path, "user", priority: 2),
        build_item("New project", nil, routes.new_project_path, "plus", priority: 3)
      ]
    end

    def project_items
      memberships = ProjectMembership.where(user: @user).index_by(&:project_id)
      projects = Project.visible_to(@user).includes(:lists, :avatar_attachment).order(:created_at, :id)

      projects.flat_map do |project|
        membership = memberships[project.id]
        items = [
          build_item(project.name, "Dashboard", routes.project_dashboard_path(project), "home", section_image: "icon-project-dashboard.svg", project: project, priority: 0)
        ]

        if membership
          items << build_item("Tasks", project.name, routes.project_tasks_path(project), "circle-check", section_image: "icon-project-tasks.svg", project: project, priority: 2)
          items << build_item("Notes", project.name, routes.project_notes_path(project), "note", section_image: "icon-project-notes.svg", project: project, priority: 2)
          unless project.personal?
            items << build_item("People", project.name, routes.project_people_path(project), "user", project: project, priority: 3)
          end
          if membership.allowed_update_project?
            items << build_item("Settings", project.name, routes.edit_project_path(project), "settings", project: project, priority: 3)
          end

          project.lists.each do |list|
            items << build_item(list.name, "#{project.name} · Task list", routes.project_task_list_path(project, list), "list", project: project, priority: 4)
          end
        end

        items
      end
    end

    def build_item(name, subtitle, path, icon, priority:, section_image: nil, project: nil)
      text = normalize_text([ name, subtitle ].compact.join(" "))
      Item.new(
        name: name,
        subtitle: subtitle,
        path: path,
        icon: icon,
        section_image: section_image,
        project: project,
        priority: priority,
        searchable_text: text
      )
    end

    def score(item)
      words = item.searchable_text.split
      name_text = normalize_text(item.name)
      name_words = name_text.split

      return nil unless @terms.all? { |term| item.searchable_text.include?(term) }

      rank = 0
      rank -= 10 if name_text == @search_term
      rank -= 8 if item.searchable_text == @search_term
      rank -= 6 if name_text.start_with?(@search_term)

      @terms.each do |term|
        if name_words.any? { |word| word == term }
          rank -= 4
        elsif name_words.any? { |word| word.start_with?(term) }
          rank -= 3
        elsif words.any? { |word| word.start_with?(term) }
          rank -= 2
        else
          rank -= 1
        end
      end

      [ rank, item ]
    end

    def normalize_text(value)
      ActiveSupport::Inflector.transliterate(value.to_s).downcase.strip
    end
end
