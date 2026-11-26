require "test_helper"

class RecordTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @project = Project.create!(name: "Projectile", user: @user)
  end

  test "creates and queries a task through its record" do
    record = @project.records.create!(user: @user, recordable: Task.new(body: "<p>First task</p>"))

    assert record.task?
    assert_equal record, record.task.record
    assert_equal @user, record.user
    assert_equal @project, record.project
    assert_equal [ record ], @project.records.tasks.to_a
    assert_equal "First task", record.task.body.to_plain_text
    assert_not record.task.completed?
  end

  test "updates the record timestamp when its task changes" do
    record = @project.records.create!(user: @user, recordable: Task.new)
    updated_at = record.updated_at

    travel 1.minute do
      record.task.update!(completed: true)

      assert record.task.reload.completed?
      assert_operator record.reload.updated_at, :>, updated_at
    end
  end

  test "destroys its task and rich text with the record" do
    record = @project.records.create!(user: @user, recordable: Task.new(body: "First task"))
    task = record.task
    rich_text = task.rich_text_body

    record.destroy!

    assert_not Task.exists?(task.id)
    assert_not ActionText::RichText.exists?(rich_text.id)
  end

  test "destroys records and tasks with the project" do
    record = @project.records.create!(user: @user, recordable: Task.new)
    task = record.task

    @project.destroy!

    assert_not Record.exists?(record.id)
    assert_not Task.exists?(task.id)
  end
end
