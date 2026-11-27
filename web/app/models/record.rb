class Record < ApplicationRecord
  include Discussable

  belongs_to :project
  belongs_to :user

  delegated_type :recordable, types: %w[ Task Note ], dependent: :destroy
end
