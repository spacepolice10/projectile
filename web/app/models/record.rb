class Record < ApplicationRecord
  include Discussable
  include Favoritable
  include ActivityTracking

  belongs_to :project
  belongs_to :user

  delegated_type :recordable, types: %w[ Task Note Post ], dependent: :destroy
end
