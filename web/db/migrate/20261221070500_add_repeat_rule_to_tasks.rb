class AddRepeatRuleToTasks < ActiveRecord::Migration[8.1]
  def change
    add_column :tasks, :repeat_rule, :string
  end
end
