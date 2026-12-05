require "test_helper"

class Project::TimelineTest < ActiveSupport::TestCase
  test "paginates a mixed timeline with identical timestamps without duplicates" do
    user = users(:one)
    project = Project.create!(name: "Projectile", user: user)

    freeze_time do
      26.times do |i|
        project.records.create!(user: user, recordable: Post.new(body: "Post #{i}"))
        project.records.create!(user: user, recordable: Task.new(body: "Task #{i}"))
      end

      first = Project::Timeline.new(project)
      assert_equal 50, first.entries.size
      assert first.next_cursor

      second = Project::Timeline.new(project, before: first.next_cursor)
      assert_equal 2, second.entries.size
      assert second.older_page?
      assert_nil second.next_cursor
      assert_empty first.entries & second.entries
      assert_equal 52, (first.entries + second.entries).size
    end
  end

  test "invalid cursors fall back to the latest page" do
    project = Project.create!(name: "Projectile", user: users(:one))
    assert_not Project::Timeline.new(project, before: "invalid").older_page?
  end
end
