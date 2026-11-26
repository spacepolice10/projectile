class Record < ApplicationRecord
  belongs_to :project
  belongs_to :user

  delegated_type :recordable, types: %w[ Task ], dependent: :destroy
end
