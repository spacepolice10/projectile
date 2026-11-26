module Discussable
  extend ActiveSupport::Concern

  included do
    has_many :messages, as: :discussable, dependent: :destroy
  end
end
