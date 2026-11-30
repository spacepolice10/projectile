class RemoveNameFromNotes < ActiveRecord::Migration[8.1]
  def change
    remove_column :notes, :name, :string
  end
end
