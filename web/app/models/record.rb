class Record < ApplicationRecord
  include Discussable
  include Favoritable

  belongs_to :project
  belongs_to :user

  delegated_type :recordable, types: %w[ Task Note Post ], dependent: :destroy, inverse_of: :record

  validates_associated :recordable, if: -> { task? || note? }
end
