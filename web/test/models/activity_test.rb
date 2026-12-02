require "test_helper"

class ActivityTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @project = Project.create!(name: "Projectile", user: @user)
  end

  test "captures task creation body edits completion and deletion" do
    record = @project.records.create!(user: @user, recordable: Task.new(body: "<p>First task</p>"))
    created = @project.activities.sole
    assert_equal "task_created", created.action
    assert_equal @user, created.creator
    assert_equal "First task", created.activityable_name

    Current.set(session: users(:two).sessions.create!) do
      assert_difference "Activity.count", 1 do
        record.task.update!(body: "<p>Edited task</p>")
      end
      updated = @project.activities.reverse_chronologically.first
      assert_equal "task_updated", updated.action
      assert_equal users(:two), updated.creator
      assert_equal "Edited task", updated.activityable_name
      assert_equal [ "body" ], updated.particulars.fetch("fields")

      assert_difference "Activity.count", 1 do
        record.task.update!(completed: true)
      end
      assert_equal "task_completed", @project.activities.reverse_chronologically.first.action

      assert_difference "Activity.count", 1 do
        record.task.update!(completed: false)
      end
      assert_equal "task_reopened", @project.activities.reverse_chronologically.first.action

      assert_difference "Activity.count", 2 do
        record.task.update!(body: "<p>Edited again</p>", completed: true)
      end
      assert_equal %w[ task_completed task_updated ], @project.activities.reverse_chronologically.limit(2).pluck(:action)

      assert_no_difference "Activity.count" do
        record.task.update!(completed: true)
        record.touch
      end

      assert_difference "Activity.count", 1 do
        record.destroy!
      end
    end

    deleted = @project.activities.reverse_chronologically.first
    assert_equal "task_deleted", deleted.action
    assert_equal "Edited again", deleted.activityable_name
    assert_equal users(:two), deleted.creator
    assert_nil deleted.activityable_id
    assert_nil deleted.activityable_type
    assert_nil created.reload.activityable_id
    assert_nil created.activityable_type
  end

  test "captures note changes without capturing posts" do
    record = @project.records.create!(user: @user, recordable: Note.new(body: "<p>Note</p>"))
    record.note.update!(body: "<p>Updated note</p>")
    assert_no_difference "Activity.count" do
      record.note.update!(body: "<p>Updated note</p>")
      post = @project.records.create!(user: @user, recordable: Post.new(body: "<p>Post</p>"))
      post.post.update!(body: "<p>Edited post</p>")
      post.destroy!
    end
    record.destroy!

    assert_equal %w[ note_deleted note_updated note_created ], @project.activities.reverse_chronologically.pluck(:action)
  end

  test "description uses the captured names and domain action" do
    record = @project.records.create!(user: @user, recordable: Task.new(body: "First task"))
    created = @project.activities.sole
    assert_equal record, created.activityable
    assert_equal "Alex created a task: First task", created.description.to_plain_text

    Current.set(session: @user.sessions.create!) do
      record.task.update!(completed: true)
      assert_equal "Alex completed a task: First task", @project.activities.reverse_chronologically.first.description.to_plain_text
      record.task.update!(completed: false)
      assert_equal "Alex reopened a task: First task", @project.activities.reverse_chronologically.first.description.to_plain_text
    end
  end

  test "rolls activity back with the mutation" do
    assert_no_difference [ "Activity.count", "Record.count" ] do
      Record.transaction do
        @project.records.create!(user: @user, recordable: Task.new(body: "Rolled back"))
        raise ActiveRecord::Rollback
      end
    end
  end

  test "removing a project removes its activities" do
    @project.records.create!(user: @user, recordable: Task.new(body: "Task"))
    assert_difference "Activity.count", -1 do
      @project.destroy!
    end
  end
end
