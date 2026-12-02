require "test_helper"

class ActivityTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @project = Project.create!(name: "Projectile", user: @user)
  end

  test "tracks task creation body edits completion and deletion" do
    record = @project.records.create!(user: @user, recordable: Task.new(body: "<p>First task</p>"))
    created = @project.activities.sole
    assert_equal "task_created", created.action
    assert_equal @user, created.creator
    assert_equal "First task", created.record_name

    Current.set(session: users(:two).sessions.create!) do
      assert_difference "Activity.count", 1 do
        record.task.update!(body: "<p>Edited task</p>")
      end
      updated = @project.activities.reverse_chronologically.first
      assert_equal "task_updated", updated.action
      assert_equal users(:two), updated.creator
      assert_equal "Edited task", updated.record_name
      assert_equal [ "body" ], updated.particulars.fetch("fields")

      assert_difference "Activity.count", 1 do
        record.task.update!(completed: true)
      end
      assert_equal [ "completed" ], @project.activities.reverse_chronologically.first.particulars.fetch("fields")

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
    assert_equal "Edited task", deleted.record_name
    assert_equal users(:two), deleted.creator
    assert_nil deleted.record_id
    assert_nil created.reload.record_id
  end

  test "tracks note changes without tracking posts" do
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
